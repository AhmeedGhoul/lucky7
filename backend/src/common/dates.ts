/**
 * Calendar-date helpers. FinBardo works with plain dates ("2026-11-04"), not timestamps,
 * and "today" means today in Tunisia, whatever the server's own timezone is.
 *
 * A date-only value is represented as a JS Date at 00:00 UTC, which is what Prisma
 * uses for `@db.Date` columns.
 */
export const LC_TIMEZONE = 'Africa/Tunis';

export type Period = 'today' | 'yesterday' | 'this_week' | 'this_month';
export const PERIODS: readonly Period[] = [
  'today',
  'yesterday',
  'this_week',
  'this_month',
];

export interface DateRange {
  from: string; // inclusive, YYYY-MM-DD
  to: string; // inclusive, YYYY-MM-DD
}

const DATE_ONLY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

/** "YYYY-MM-DD" for the given instant, in the LC's timezone. */
export function todayIn(now: Date, timeZone = LC_TIMEZONE): string {
  // en-CA formats as YYYY-MM-DD.
  return new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

export function isValidDateOnly(value: string): boolean {
  const m = DATE_ONLY_RE.exec(value);
  if (!m) return false;
  const d = parseDateOnly(value);
  if (Number.isNaN(d.getTime())) return false; // e.g. month 13
  return formatDateOnly(d) === value; // rejects 2026-02-30
}

/** "2026-11-04" -> Date 2026-11-04T00:00:00Z */
export function parseDateOnly(value: string): Date {
  return new Date(`${value}T00:00:00.000Z`);
}

/** Date (date-only, UTC midnight) -> "2026-11-04" */
export function formatDateOnly(date: Date): string {
  return date.toISOString().slice(0, 10);
}

export function addDays(value: string, days: number): string {
  const d = parseDateOnly(value);
  d.setUTCDate(d.getUTCDate() + days);
  return formatDateOnly(d);
}

/** Inclusive date range for a named period. Weeks start on Monday. */
export function periodRange(
  period: Period,
  now: Date,
  timeZone = LC_TIMEZONE,
): DateRange {
  const today = todayIn(now, timeZone);
  switch (period) {
    case 'today':
      return { from: today, to: today };
    case 'yesterday': {
      const y = addDays(today, -1);
      return { from: y, to: y };
    }
    case 'this_week': {
      const dow = parseDateOnly(today).getUTCDay(); // 0 = Sunday
      const monday = addDays(today, -((dow + 6) % 7));
      return { from: monday, to: addDays(monday, 6) };
    }
    case 'this_month': {
      const first = `${today.slice(0, 8)}01`;
      const d = parseDateOnly(first);
      d.setUTCMonth(d.getUTCMonth() + 1);
      d.setUTCDate(0); // last day of the month
      return { from: first, to: formatDateOnly(d) };
    }
  }
}
