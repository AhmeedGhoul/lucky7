import { Prisma } from '@prisma/client';

const ZERO = new Prisma.Decimal(0);

/** Amount of a personal-funds expense not yet reimbursed (reversed reimbursements don't count). */
export function remainingToReimburse(e: {
  amount: Prisma.Decimal;
  reimbursementAllocations: {
    amount: Prisma.Decimal;
    movement: { reversedAt: Date | null };
  }[];
}): Prisma.Decimal {
  const reimbursed = e.reimbursementAllocations
    .filter((a) => a.movement.reversedAt === null)
    .reduce((s, a) => s.plus(a.amount), ZERO);
  return e.amount.minus(reimbursed);
}
