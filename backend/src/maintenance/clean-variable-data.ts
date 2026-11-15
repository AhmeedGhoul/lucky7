/**
 * V34: empty the database of everything that varies, keeping the set-up. One-off, run by hand.
 *
 *   node dist/maintenance/clean-variable-data.js            dry run: counts only, changes nothing
 *   node dist/maintenance/clean-variable-data.js --yes      really deletes (one transaction)
 *
 * Kept: users (their link to a person is cleared) and their sessions, Chart of Accounts, semesters,
 * budgets and budget lines, exchange fee rates, Prisma's migration history.
 * Removed: transactions, treasury movements, reconciliations, reimbursements, the journal, receipts
 * (rows and files), exchange participants / collections / payments and the sync history and
 * watermark (the next GIS sync starts from the beginning), National Committee payables and payments,
 * To-Dos, approvals, conflicts, retry keys, budget change history, the audit log, and every person
 * (LC members and others).
 *
 * The ledger, audit log and exchange tables are protected by triggers (never edited or deleted in
 * normal use). This script turns those triggers off only inside its own transaction and turns them
 * back on before committing: if anything fails, nothing is deleted and the protection stays.
 * Take a backup first (a Neon branch, or pg_dump: docs/DEPLOYMENT.md §7).
 */
import { PrismaClient } from '@prisma/client';
import { storageFromConfig } from '../storage/storage.module';

/** Order matters only for the row counts; TRUNCATE … CASCADE handles the links. */
export const VARIABLE_TABLES = [
  'sync_conflicts',
  'idempotency_keys',
  'approval_requests',
  'todo_items',
  'nc_payments',
  'nc_payable_lines',
  'nc_payables',
  'exchange_payments',
  'exchange_collections',
  'exchange_participants',
  'exchange_sync_runs',
  'exchange_sync_state',
  'reimbursement_allocations',
  'attachments',
  'reconciliations',
  'payment_movements',
  'journal_lines',
  'journal_entries',
  'financial_events',
  'budget_changes',
  'audit_logs',
  'persons',
] as const;

/** Tables whose protection triggers are lifted for the duration of the transaction. */
const PROTECTED = [
  'journal_entries',
  'journal_lines',
  'audit_logs',
  'exchange_participants',
  'exchange_collections',
  'exchange_payments',
];

export const KEPT_TABLES = [
  'users',
  'refresh_tokens',
  'chart_of_accounts',
  'semesters',
  'budgets',
  'budget_lines',
  'exchange_fee_rates',
  '_prisma_migrations',
];

async function counts(prisma: PrismaClient, tables: readonly string[]) {
  const out: Record<string, number> = {};
  for (const t of tables) {
    const rows = await prisma.$queryRawUnsafe<{ n: bigint }[]>(
      `SELECT count(*)::bigint AS n FROM "${t}"`,
    );
    out[t] = Number(rows[0].n);
  }
  return out;
}

export async function cleanVariableData(
  prisma: PrismaClient,
  options: { apply: boolean; log?: (line: string) => void },
): Promise<{ removed: Record<string, number>; files: string[] }> {
  const log = options.log ?? ((l: string) => console.log(l));
  const removed = await counts(prisma, VARIABLE_TABLES);
  const files = (
    await prisma.attachment.findMany({ select: { storageKey: true } })
  ).map((a) => a.storageKey);
  log(options.apply ? 'Removing:' : 'Dry run. Would remove:');
  for (const [t, n] of Object.entries(removed)) log(`  ${t}: ${n}`);
  log(`  receipt files in storage: ${files.length}`);
  const kept = await counts(prisma, KEPT_TABLES);
  log('Keeping:');
  for (const [t, n] of Object.entries(kept)) log(`  ${t}: ${n}`);
  if (!options.apply) {
    log('Nothing changed. Run again with --yes to delete.');
    return { removed, files };
  }

  await prisma.$transaction(
    async (tx) => {
      for (const t of PROTECTED) {
        await tx.$executeRawUnsafe(`ALTER TABLE "${t}" DISABLE TRIGGER USER`);
      }
      // Users stay; their link to a person (about to be removed) is cleared.
      await tx.$executeRawUnsafe(`UPDATE "users" SET "personId" = NULL`);
      // TRUNCATE (fast, all at once) for everything except persons: users keep a foreign key to
      // persons, so that table is emptied row by row once no user points to it.
      await tx.$executeRawUnsafe(
        `TRUNCATE ${VARIABLE_TABLES.filter((t) => t !== 'persons')
          .map((t) => `"${t}"`)
          .join(', ')}`,
      );
      await tx.$executeRawUnsafe(`DELETE FROM "persons"`);
      for (const t of PROTECTED) {
        await tx.$executeRawUnsafe(`ALTER TABLE "${t}" ENABLE TRIGGER USER`);
      }
    },
    { timeout: 120_000 },
  );
  log('Database cleaned.');
  return { removed, files };
}

/** Receipt files: after the commit, best effort (a leftover file is harmless). */
async function deleteFiles(keys: string[], log: (l: string) => void) {
  if (keys.length === 0) return;
  const env = (k: string) => process.env[k];
  const storage = storageFromConfig({
    getOrThrow: (k: string) => {
      const v = env(k);
      if (!v) throw new Error(`${k} is not set`);
      return v;
    },
    get: (k: string, d?: unknown) => env(k) ?? d,
  } as never);
  let failed = 0;
  for (const key of keys) {
    try {
      await storage.delete(key);
    } catch {
      failed++;
    }
  }
  log(
    `Receipt files deleted: ${keys.length - failed}, left in storage: ${failed}.`,
  );
}

async function main() {
  const apply = process.argv.includes('--yes');
  const prisma = new PrismaClient();
  try {
    const { files } = await cleanVariableData(prisma, { apply });
    if (apply) await deleteFiles(files, (l) => console.log(l));
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  main().catch((e: unknown) => {
    console.error(e);
    process.exit(1);
  });
}
