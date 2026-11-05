import { NormalBalance, Prisma } from '@prisma/client';

/** One person's summed journal lines on a per-person control account. */
export interface PersonSums {
  personId: string | null;
  debit: Prisma.Decimal | null;
  credit: Prisma.Decimal | null;
}

export interface PersonRef {
  id: string;
  fullName: string;
  type: string;
}

export interface MemberPosition {
  person: PersonRef;
  amount: string;
}

/**
 * Per-person balances of one control account (spec §3.2), computed from journal lines.
 * Only non-zero rows are kept, largest first, then by name.
 */
export function toPositions(
  sums: PersonSums[],
  normalBalance: NormalBalance,
  people: Map<string, PersonRef>,
): MemberPosition[] {
  const zero = new Prisma.Decimal(0);
  return sums
    .flatMap((s) => {
      if (!s.personId) return [];
      const debit = s.debit ?? zero;
      const credit = s.credit ?? zero;
      const amount =
        normalBalance === NormalBalance.DEBIT
          ? debit.minus(credit)
          : credit.minus(debit);
      const person = people.get(s.personId);
      if (amount.isZero() || !person) return [];
      return [{ person, amount }];
    })
    .sort(
      (a, b) =>
        b.amount.comparedTo(a.amount) ||
        a.person.fullName.localeCompare(b.person.fullName),
    )
    .map((p) => ({ person: p.person, amount: p.amount.toFixed(3) }));
}
