import {
  ExchangeCategory,
  ExchangeDuration,
  NcComponent,
  Prisma,
} from '@prisma/client';

/**
 * National Committee rates (spec §8.1–8.3, Appendix B). The applied rate is stored on each payable
 * line, so a later rate change never alters a month already calculated (spec §8.4).
 * A4: 35 TND per iGTa / iGTe realization, every duration. Rates live here, effective from a date (A34).
 */
export interface NcRate {
  component: NcComponent;
  /** Null = every duration. */
  duration: ExchangeDuration | null;
  amount: string;
  effectiveFrom: string; // YYYY-MM-DD
}

const FROM = '2026-01-01';
const rate = (
  component: NcComponent,
  duration: ExchangeDuration | null,
  amount: string,
): NcRate => ({ component, duration, amount, effectiveFrom: FROM });

export const NC_RATES: readonly NcRate[] = [
  rate('FIXED', null, '798.180'),
  rate('OGV', null, '67.000'),
  rate('OGTA', 'SHORT', '80.000'),
  rate('OGTA', 'MID', '90.000'),
  rate('OGTA', 'LONG', '100.000'),
  rate('OGTE', 'SHORT', '80.000'),
  rate('OGTE', 'MID', '90.000'),
  rate('OGTE', 'LONG', '100.000'),
  rate('IGV', null, '50.000'),
  rate('IGTA', null, '35.000'),
  rate('IGTE', null, '35.000'),
];

/** A1: where each component's payment posts (Chart of Accounts names). */
export const NC_ACCOUNT_BY_COMPONENT: Record<NcComponent, string> = {
  FIXED: 'LC | Entity Affiliation Fee Costs: Fixed Payment',
  OGV: 'LC | Entity Affiliation Fee Costs: oGV Royalty',
  OGTA: 'LC | Entity Affiliation Fee Costs: oGTa Royalty',
  OGTE: 'LC | Entity Affiliation Fee Costs: oGTe Royalty',
  IGV: 'LC | Entity Affiliation Fee Costs: iGV Royalty',
  IGTA: 'LC | Entity Affiliation Fee Costs: iGTa Royalty',
  IGTE: 'LC | Entity Affiliation Fee Costs: iGTe Royalty',
};

/** Line order on screen and for paying a month in parts: fixed first, then outgoing, then incoming. */
export const COMPONENT_ORDER: readonly NcComponent[] = [
  'FIXED',
  'OGV',
  'OGTA',
  'OGTE',
  'IGV',
  'IGTA',
  'IGTE',
];
const DURATION_ORDER: readonly (ExchangeDuration | null)[] = [
  null,
  'SHORT',
  'MID',
  'LONG',
];

/** oGTa / oGTe are priced per duration; every other component has one rate. */
export function pricedByDuration(c: NcComponent): boolean {
  return c === 'OGTA' || c === 'OGTE';
}

/** The rate in force on `day` (latest effectiveFrom on or before it), or null. */
export function rateFor(
  component: NcComponent,
  duration: ExchangeDuration | null,
  day: string,
  rates: readonly NcRate[] = NC_RATES,
): Prisma.Decimal | null {
  const byDuration = pricedByDuration(component);
  if (byDuration && duration === null) return null;
  const want = byDuration ? duration : null;
  const found = rates
    .filter(
      (r) =>
        r.component === component &&
        r.duration === want &&
        r.effectiveFrom <= day,
    )
    .sort((a, b) => b.effectiveFrom.localeCompare(a.effectiveFrom))[0];
  return found ? new Prisma.Decimal(found.amount) : null;
}

export interface CountedParticipant {
  category: ExchangeCategory | null;
  duration: ExchangeDuration | null;
}

export interface CalculatedLine {
  component: NcComponent;
  duration: ExchangeDuration | null;
  count: number;
  rate: Prisma.Decimal;
  amount: Prisma.Decimal;
}

export interface Calculation {
  lines: CalculatedLine[];
  total: Prisma.Decimal;
  /** Participants that could not be priced (no category, or an oGT without a duration): to review. */
  unpriced: number;
}

/**
 * One month (spec §8.4): the fixed payment once, plus count × rate for each product
 * (APDs for outgoing, realizations for incoming; the caller passes the month's participants).
 */
export function calculateMonth(
  participants: readonly CountedParticipant[],
  firstDay: string, // YYYY-MM-01
  rates: readonly NcRate[] = NC_RATES,
): Calculation {
  const counts = new Map<string, number>();
  let unpriced = 0;
  for (const p of participants) {
    if (!p.category) {
      unpriced++;
      continue;
    }
    const component = p.category as NcComponent;
    const duration = pricedByDuration(component) ? p.duration : null;
    if (rateFor(component, duration, firstDay, rates) === null) {
      unpriced++;
      continue;
    }
    const key = `${component}|${duration ?? ''}`;
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }

  const lines: CalculatedLine[] = [];
  const fixed = rateFor('FIXED', null, firstDay, rates);
  if (fixed)
    lines.push({
      component: 'FIXED',
      duration: null,
      count: 1,
      rate: fixed,
      amount: fixed,
    });
  for (const [key, count] of counts) {
    const [component, d] = key.split('|') as [NcComponent, string];
    const duration = d === '' ? null : (d as ExchangeDuration);
    const r = rateFor(component, duration, firstDay, rates)!;
    lines.push({ component, duration, count, rate: r, amount: r.times(count) });
  }
  lines.sort(compareLines);
  const total = lines.reduce((s, l) => s.plus(l.amount), new Prisma.Decimal(0));
  return { lines, total, unpriced };
}

export function compareLines(
  a: { component: NcComponent; duration: ExchangeDuration | null },
  b: { component: NcComponent; duration: ExchangeDuration | null },
): number {
  return (
    COMPONENT_ORDER.indexOf(a.component) -
      COMPONENT_ORDER.indexOf(b.component) ||
    DURATION_ORDER.indexOf(a.duration) - DURATION_ORDER.indexOf(b.duration)
  );
}

// ── Months ──

/** "2026-11" → "2026-11-01". */
export const firstDayOf = (month: string) => `${month}-01`;

export function addMonths(month: string, n: number): string {
  const [y, m] = month.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1 + n, 1)).toISOString().slice(0, 7);
}

/** Default "pay by": the last day of the next month. */
export function defaultDueDate(month: string): string {
  const d = new Date(`${addMonths(month, 2)}-01T00:00:00Z`);
  d.setUTCDate(0);
  return d.toISOString().slice(0, 10);
}

export type NcStatus = 'NOT_CALCULATED' | 'UNPAID' | 'PARTIAL' | 'PAID';

export function ncStatus(
  calculated: boolean,
  total: Prisma.Decimal,
  paid: Prisma.Decimal,
): NcStatus {
  if (!calculated) return 'NOT_CALCULATED';
  if (paid.greaterThanOrEqualTo(total)) return 'PAID';
  return paid.isZero() ? 'UNPAID' : 'PARTIAL';
}

/** Not fully paid and the "pay by" date has passed. */
export function isOverdue(status: NcStatus, dueDate: string, today: string) {
  return status !== 'PAID' && today > dueDate;
}
