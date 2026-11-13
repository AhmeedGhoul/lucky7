import { Prisma } from '@prisma/client';
import type { PaymentStatus } from './dto/exchange.dto';

export interface CollectionAmounts {
  expected: string | null;
  paid: string;
  outstanding: string | null;
  status: PaymentStatus;
}

/**
 * Paid, outstanding and status are always computed from the non-reversed payments,
 * never stored. No expected amount yet -> "TO_BE_SET". A re-approved participant (V22) owes
 * nothing -> "REAPPROVED".
 */
export function collectionAmounts(
  expected: Prisma.Decimal | null,
  payments: { amount: Prisma.Decimal; reversedAt: Date | null }[],
  reapproved = false,
): CollectionAmounts {
  const paid = payments
    .filter((p) => p.reversedAt === null)
    .reduce((sum, p) => sum.plus(p.amount), new Prisma.Decimal(0));
  if (reapproved)
    return {
      expected: '0.000',
      paid: paid.toFixed(3),
      outstanding: '0.000',
      status: 'REAPPROVED',
    };
  if (expected === null)
    return {
      expected: null,
      paid: paid.toFixed(3),
      outstanding: null,
      status: 'TO_BE_SET',
    };
  const outstanding = Prisma.Decimal.max(expected.minus(paid), 0);
  const status: PaymentStatus = paid.isZero()
    ? 'UNPAID'
    : paid.lessThan(expected)
      ? 'PARTIAL'
      : 'PAID';
  return {
    expected: expected.toFixed(3),
    paid: paid.toFixed(3),
    outstanding: outstanding.toFixed(3),
    status,
  };
}
