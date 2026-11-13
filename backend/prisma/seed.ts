/**
 * Seeds reference data only: the Chart of Accounts.
 * Safe to run many times (upsert by name). Run with: npx prisma db seed
 */
import { PrismaClient } from '@prisma/client';
import { buildChartOfAccounts } from '../src/chart-of-accounts/chart-of-accounts.builder';
import { SEED_FEE_RATES } from '../src/exchange/fee-lookup';

const prisma = new PrismaClient();

async function main(): Promise<void> {
  const rows = buildChartOfAccounts();
  const idByName = new Map<string, string>();

  // Rows are ordered parents-first, so each parent id is known before its children.
  for (const { parentName, ...row } of rows) {
    const parentId = parentName ? idByName.get(parentName) : null;
    const data = { ...row, parentId: parentId ?? null };
    const saved = await prisma.chartOfAccount.upsert({
      where: { name: row.name },
      create: data,
      update: data,
    });
    idByName.set(saved.name, saved.id);
  }

  console.log(`Chart of Accounts seeded: ${rows.length} rows`);

  // Exchange fee table (V8). A rate already used to price a participant is never rewritten
  // (A22: an amount due is never re-priced); an unused one is corrected to the V8 value.
  for (const rate of SEED_FEE_RATES) {
    const effectiveFrom = new Date(`${rate.effectiveFrom}T00:00:00.000Z`);
    const key = {
      category: rate.category,
      duration: rate.duration,
      effectiveFrom,
    };
    const existing = await prisma.exchangeFeeRate.findUnique({
      where: { category_duration_effectiveFrom: key },
      include: { _count: { select: { collections: true } } },
    });
    if (!existing) {
      await prisma.exchangeFeeRate.create({ data: { ...rate, effectiveFrom } });
    } else if (existing.amount.toFixed(3) !== rate.amount) {
      if (existing._count.collections === 0)
        await prisma.exchangeFeeRate.update({
          where: { id: existing.id },
          data: { amount: rate.amount },
        });
      else
        console.warn(
          `Fee ${rate.category} ${rate.duration} kept at ${existing.amount.toFixed(3)}: already used by ${existing._count.collections} participant(s)`,
        );
    }
  }
  console.log(`Exchange fee rates seeded: ${SEED_FEE_RATES.length} rows`);
}

main()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(() => void prisma.$disconnect());
