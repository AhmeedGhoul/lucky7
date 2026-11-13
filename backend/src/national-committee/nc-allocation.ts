import { Prisma } from '@prisma/client';

export interface AccountDue {
  accountId: string;
  /** What the month owes on this account (sum of its lines). */
  due: Prisma.Decimal;
  /** Already paid on it by payments that are not reversed. */
  paid: Prisma.Decimal;
}

/**
 * Splits a payment over the month's expense accounts (A1), in line order: whatever is still owed
 * on the first account, then the next. A part payment pays the fixed component first.
 * Uses what each account has really received, so reversing an earlier payment never makes an
 * account receive more than it is owed. The caller has checked amount <= total outstanding.
 */
export function allocatePayment(
  amount: Prisma.Decimal,
  accounts: readonly AccountDue[],
): { accountId: string; amount: Prisma.Decimal }[] {
  const out: { accountId: string; amount: Prisma.Decimal }[] = [];
  let left = amount;
  for (const a of accounts) {
    if (left.lessThanOrEqualTo(0)) break;
    const open = Prisma.Decimal.max(a.due.minus(a.paid), 0);
    const part = Prisma.Decimal.min(open, left);
    if (part.greaterThan(0)) {
      out.push({ accountId: a.accountId, amount: part });
      left = left.minus(part);
    }
  }
  // A recalculation lowered an account below what it had received: the rest goes to the
  // fixed payment account (first), so the entry always balances and equals the payment.
  if (left.greaterThan(0) && accounts.length > 0) {
    const first = accounts[0].accountId;
    const existing = out.find((o) => o.accountId === first);
    if (existing) existing.amount = existing.amount.plus(left);
    else out.unshift({ accountId: first, amount: left });
  }
  return out;
}
