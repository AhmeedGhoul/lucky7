import { ExchangeCategory, ExchangeDuration, Prisma } from '@prisma/client';

/** Seeded by prisma/seed.ts (A3). Other categories have no fee yet: "to be set" (Q4 / GA-Q1). */
export const SEED_FEE_RATES: {
  category: ExchangeCategory;
  duration: ExchangeDuration;
  amount: string;
  effectiveFrom: string;
}[] = [
  {
    category: 'IGTA',
    duration: 'SHORT',
    amount: '250.000',
    effectiveFrom: '2026-01-01',
  },
  {
    category: 'IGTA',
    duration: 'MID',
    amount: '320.000',
    effectiveFrom: '2026-01-01',
  },
  {
    category: 'IGTA',
    duration: 'LONG',
    amount: '350.000',
    effectiveFrom: '2026-01-01',
  },
  {
    category: 'IGTE',
    duration: 'SHORT',
    amount: '250.000',
    effectiveFrom: '2026-01-01',
  },
  {
    category: 'IGTE',
    duration: 'MID',
    amount: '320.000',
    effectiveFrom: '2026-01-01',
  },
  {
    category: 'IGTE',
    duration: 'LONG',
    amount: '350.000',
    effectiveFrom: '2026-01-01',
  },
];

export interface FeeRateRow {
  id: string;
  category: ExchangeCategory;
  duration: ExchangeDuration;
  amount: Prisma.Decimal;
  effectiveFrom: Date;
}

/**
 * The rate in force on `referenceDate` for (category, duration): the one with the latest
 * effectiveFrom that is not after the reference date. Null when there is none — the amount
 * due is then "to be set" and the participant is flagged. Never inferred from NC rates (A3).
 */
export function pickFeeRate(
  rates: readonly FeeRateRow[],
  category: ExchangeCategory | null,
  duration: ExchangeDuration | null,
  referenceDate: Date | null,
): FeeRateRow | null {
  if (!category || !duration || !referenceDate) return null;
  const day = referenceDate.toISOString().slice(0, 10);
  let best: FeeRateRow | null = null;
  for (const r of rates) {
    if (r.category !== category || r.duration !== duration) continue;
    if (r.effectiveFrom.toISOString().slice(0, 10) > day) continue;
    if (!best || r.effectiveFrom > best.effectiveFrom) best = r;
  }
  return best;
}
