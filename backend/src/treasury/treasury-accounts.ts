import { Prisma } from '@prisma/client';
import { PNL_CLASSIFICATIONS } from '../chart-of-accounts/chart-of-accounts.builder';
import type { LineInput } from '../ledger/ledger.validation';
import { isLocation, type TreasuryLocation } from './locations';
import {
  MOVEMENT_ACCOUNT_KEYS,
  type MovementAccountKey,
  type MovementAccounts,
} from './movement-posting';

/** Loads the system accounts treasury posting needs (id by systemKey). */
export async function loadMovementAccounts(
  tx: Prisma.TransactionClient,
): Promise<MovementAccounts> {
  const rows = await tx.chartOfAccount.findMany({
    where: { systemKey: { in: [...MOVEMENT_ACCOUNT_KEYS] } },
    select: { id: true, systemKey: true },
  });
  const byKey = new Map<string, string>();
  for (const r of rows) if (r.systemKey) byKey.set(r.systemKey, r.id);

  const result = {} as Record<MovementAccountKey, string>;
  for (const key of MOVEMENT_ACCOUNT_KEYS) {
    const id = byKey.get(key);
    if (!id) throw new Error(`System account ${key} is missing: run the seed`);
    result[key] = id;
  }
  return result;
}

/**
 * Safety net (CLAUDE.md: movements NEVER touch P&L). Throws if any line hits a P&L account.
 * This is a programming error, not a user error, so it is a plain Error (500).
 */
export async function assertNoPnlLines(
  tx: Prisma.TransactionClient,
  lines: LineInput[],
): Promise<void> {
  const pnl = await tx.chartOfAccount.findMany({
    where: {
      id: { in: lines.map((l) => l.accountId) },
      classification: { in: [...PNL_CLASSIFICATIONS] },
    },
    select: { name: true },
  });
  if (pnl.length > 0) {
    throw new Error(
      `Treasury movement must not post to P&L accounts: ${pnl.map((a) => a.name).join(', ')}`,
    );
  }
}

/** Account systemKey -> location key, or null if the account is not a cash location. */
export function locationOf(
  account: { systemKey: string | null } | null,
): TreasuryLocation | null {
  return account && isLocation(account.systemKey) ? account.systemKey : null;
}
