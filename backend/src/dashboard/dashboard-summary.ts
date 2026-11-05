import { addDays } from '../common/dates';

/**
 * Pure: the `count` months ending with the month of `today` (YYYY-MM-DD), oldest first, as YYYY-MM.
 * Used for the dashboard's net-result trend.
 */
export function lastMonths(today: string, count: number): string[] {
  const [y, m] = today.slice(0, 7).split('-').map(Number);
  const out: string[] = [];
  for (let i = count - 1; i >= 0; i--) {
    const index = y * 12 + (m - 1) - i;
    const year = Math.floor(index / 12);
    const month = (index % 12) + 1;
    out.push(`${year}-${String(month).padStart(2, '0')}`);
  }
  return out;
}

/** Draft/Pending items dated more than this many days ago need attention (spec §14.1). */
export const STALE_DAYS = 7;

/**
 * Pure: the latest transaction date (YYYY-MM-DD) that counts as stale: dated more than
 * `days` days before `today`. The mobile list filter uses the same rule, so counts match the list.
 */
export function staleUntil(today: string, days = STALE_DAYS): string {
  return addDays(today, -(days + 1));
}
