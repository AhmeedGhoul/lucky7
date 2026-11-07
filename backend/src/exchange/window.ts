import { addDays, todayIn } from '../common/dates';

export const DEFAULT_OVERLAP_HOURS = 48;

export interface SyncWindow {
  from: string; // YYYY-MM-DD, inclusive
  to: string; // YYYY-MM-DD
}

/** The 1st of the current month in Tunisia, e.g. "2026-11-01". */
export function firstOfMonth(now: Date): string {
  return `${todayIn(now).slice(0, 8)}01`;
}

/**
 * The date range to ask GIS for (gap analysis §5, step 2):
 * - no watermark yet (first run): from the 1st of the current month, Africa/Tunis;
 * - otherwise: from (watermark − overlap), as a Tunis date, so rows sharing the
 *   watermark's timestamp are re-read (dedupe by Application ID makes that harmless);
 * - to: tomorrow in Tunis, so everything approved/realized today is inside the range
 *   whatever the API does with the end bound.
 */
export function syncWindow(
  watermark: Date | null,
  now: Date,
  overlapHours = DEFAULT_OVERLAP_HOURS,
): SyncWindow {
  const from = watermark
    ? todayIn(new Date(watermark.getTime() - overlapHours * 3_600_000))
    : firstOfMonth(now);
  return { from, to: addDays(todayIn(now), 1) };
}

/** The latest date among the results; null if none (the watermark then stays as it was). */
export function maxObserved(dates: (Date | null)[]): Date | null {
  let max: Date | null = null;
  for (const d of dates) if (d && (!max || d > max)) max = d;
  return max;
}

/** The new watermark: the max observed, never moved backwards. */
export function nextWatermark(
  current: Date | null,
  observed: Date | null,
): Date | null {
  if (!observed) return current;
  if (!current) return observed;
  return observed > current ? observed : current;
}
