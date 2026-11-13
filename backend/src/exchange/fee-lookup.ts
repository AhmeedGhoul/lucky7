import { ExchangeCategory, ExchangeDuration, Prisma } from '@prisma/client';
import { todayIn } from '../common/dates';

/**
 * Default amounts due (VP decision V8, 2026-11-13; replaces spec §7.2 for iGTa/iGTe mid and long),
 * effective from 1 January 2026. Seeded by prisma/seed.ts. iGV has no default: its amount is
 * "to be set" by VP Finance (V8). Every amount due stays correctable per participant (A26).
 */
const V8_FEES: Record<
  Exclude<ExchangeCategory, 'IGV'>,
  Record<ExchangeDuration, string>
> = {
  OGV: { SHORT: '200.000', MID: '200.000', LONG: '200.000' },
  OGTA: { SHORT: '230.000', MID: '250.000', LONG: '280.000' },
  OGTE: { SHORT: '230.000', MID: '250.000', LONG: '280.000' },
  IGTA: { SHORT: '250.000', MID: '280.000', LONG: '320.000' },
  IGTE: { SHORT: '250.000', MID: '280.000', LONG: '320.000' },
};

export const SEED_FEE_RATES: {
  category: ExchangeCategory;
  duration: ExchangeDuration;
  amount: string;
  effectiveFrom: string;
}[] = Object.entries(V8_FEES).flatMap(([category, byDuration]) =>
  Object.entries(byDuration).map(([duration, amount]) => ({
    category: category as ExchangeCategory,
    duration: duration as ExchangeDuration,
    amount,
    effectiveFrom: '2026-01-01',
  })),
);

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
 * The reference date is a GIS timestamp; its calendar day is taken in Tunisia (A31), like
 * every other date in the app.
 */
export function pickFeeRate(
  rates: readonly FeeRateRow[],
  category: ExchangeCategory | null,
  duration: ExchangeDuration | null,
  referenceDate: Date | null,
): FeeRateRow | null {
  if (!category || !duration || !referenceDate) return null;
  const day = todayIn(referenceDate);
  let best: FeeRateRow | null = null;
  for (const r of rates) {
    if (r.category !== category || r.duration !== duration) continue;
    if (r.effectiveFrom.toISOString().slice(0, 10) > day) continue;
    if (!best || r.effectiveFrom > best.effectiveFrom) best = r;
  }
  return best;
}
