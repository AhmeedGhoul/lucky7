import { NormalBalance, Prisma } from '@prisma/client';
import { PERSON_BALANCE_KEYS, PersonBalanceKey } from './statement-rows';

/** Summed journal lines of one person on one control account. */
export interface PersonAccountSums {
  personId: string | null;
  systemKey: string | null;
  normalBalance: NormalBalance;
  debit: Prisma.Decimal | null;
  credit: Prisma.Decimal | null;
}

/** The open balances a People list row needs for its badge (decimal strings). */
export interface ListOpenBalances {
  memberHeldFunds: string;
  advancesOutstanding: string;
  /** What the LC owes the person: personal expenses + loans. */
  owedByLc: string;
}

/**
 * Pure: per-person open balances for a page of people, from grouped journal lines.
 * Every requested id gets a row (zeros when it has no lines).
 */
export function toListBalances(
  ids: string[],
  sums: PersonAccountSums[],
): Map<string, ListOpenBalances> {
  const zero = new Prisma.Decimal(0);
  const acc = new Map(
    ids.map((id) => [
      id,
      Object.fromEntries(
        Object.values(PERSON_BALANCE_KEYS).map((n) => [n, zero]),
      ) as Record<
        (typeof PERSON_BALANCE_KEYS)[PersonBalanceKey],
        Prisma.Decimal
      >,
    ]),
  );
  for (const s of sums) {
    const b = s.personId ? acc.get(s.personId) : undefined;
    const key = s.systemKey as PersonBalanceKey | null;
    if (!b || !key || !(key in PERSON_BALANCE_KEYS)) continue;
    const debit = s.debit ?? zero;
    const credit = s.credit ?? zero;
    const v =
      s.normalBalance === NormalBalance.DEBIT
        ? debit.minus(credit)
        : credit.minus(debit);
    const name = PERSON_BALANCE_KEYS[key];
    b[name] = b[name].plus(v);
  }
  return new Map(
    [...acc].map(([id, b]) => [
      id,
      {
        memberHeldFunds: b.memberHeldFunds.toFixed(3),
        advancesOutstanding: b.advancesOutstanding.toFixed(3),
        owedByLc: b.owedForPersonalExpenses.plus(b.loanOwedByLc).toFixed(3),
      },
    ]),
  );
}
