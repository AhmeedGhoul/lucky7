import Decimal from 'decimal.js';

// TND only, 3 decimals, exact. Never a JS number for money.
Decimal.set({ precision: 30, rounding: Decimal.ROUND_HALF_UP });

export const D = (v: string | number | Decimal | null | undefined) => new Decimal(v ?? 0);

/** "1 234.500" (thin-space thousands, like the app). */
export function fmt(v: string | Decimal | null | undefined, opts: { sign?: boolean } = {}): string {
  const d = D(v ?? 0);
  const abs = d.abs().toFixed(3);
  const [int, dec] = abs.split('.');
  const grouped = int.replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f');
  const sign = d.isNeg() && !d.isZero() ? '−' : opts.sign && d.gt(0) ? '+' : '';
  return `${sign}${grouped}.${dec}`;
}

/** Parses what a person typed ("1 200,5" or "1200.5") into an API string ("1200.500"), or null. */
export function parseAmount(input: string): string | null {
  const s = input.replace(/[\s\u202f]/g, '').replace(',', '.');
  if (!/^\d+(\.\d{0,3})?$/.test(s)) return null;
  const d = new Decimal(s);
  if (d.lte(0)) return null;
  return d.toFixed(3);
}

/** Like parseAmount, but 0 is allowed (V41: an exchange payment of 0). */
export function parseAmountOrZero(input: string): string | null {
  const s = input.replace(/[\s\u202f]/g, '').replace(',', '.');
  if (!/^\d+(\.\d{0,3})?$/.test(s)) return null;
  return new Decimal(s).toFixed(3);
}

export function sum<T>(rows: T[], pick: (r: T) => string | null | undefined): Decimal {
  return rows.reduce((s, r) => s.plus(D(pick(r) ?? 0)), new Decimal(0));
}

export { Decimal };
