import { BadRequestException } from '@nestjs/common';
import { termLabel, termRange, termStartYear } from '../budget/term';
import {
  formatDateOnly,
  isValidDateOnly,
  parseDateOnly,
  todayIn,
} from '../common/dates';

/** term = the AIESEC year, 1 February to 31 January (V25); `year` is the year it starts. */
export const PNL_PERIODS = [
  'month',
  'semester',
  'term',
  'year',
  'custom',
] as const;
export type PnlPeriod = (typeof PNL_PERIODS)[number];

export interface PnlRangeQuery {
  period?: PnlPeriod;
  /** YYYY-MM, for period=month (default: this month). */
  month?: string;
  /** YYYY, for period=year (default: this year). */
  year?: string;
  /** For period=semester. */
  semesterId?: string;
  /** For period=custom (both required). */
  dateFrom?: string;
  dateTo?: string;
}

export interface PnlRange {
  from: string;
  to: string;
  label: string;
}

/** A semester already loaded by the caller (keeps this function free of database access). */
export interface SemesterRef {
  label: string;
  startDate: Date;
  endDate: Date;
}

const MONTH_RE = /^\d{4}-(0[1-9]|1[0-2])$/;
const YEAR_RE = /^\d{4}$/;
const MONTH_NAMES = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/** Which query parameters each period accepts; anything else is a mistake worth reporting. */
const ALLOWED: Record<PnlPeriod, (keyof PnlRangeQuery)[]> = {
  month: ['month'],
  year: ['year'],
  term: ['year'],
  semester: ['semesterId'],
  custom: ['dateFrom', 'dateTo'],
};

/**
 * Pure: turns the P&L query into an inclusive date range (spec §9.1: month, semester, year, custom).
 * `now` is "the current instant"; "this month/year" is computed in Tunis time.
 */
export function resolvePnlRange(
  q: PnlRangeQuery,
  now: Date,
  semester?: SemesterRef,
): PnlRange {
  const period = q.period ?? 'month';
  const extra = (
    ['month', 'year', 'semesterId', 'dateFrom', 'dateTo'] as const
  ).filter((k) => q[k] !== undefined && !ALLOWED[period].includes(k));
  if (extra.length > 0) {
    throw new BadRequestException(
      `period=${period} does not use: ${extra.join(', ')}`,
    );
  }
  const today = todayIn(now);

  switch (period) {
    case 'month': {
      const month = q.month ?? today.slice(0, 7);
      if (!MONTH_RE.test(month))
        throw new BadRequestException('month must be YYYY-MM');
      const [y, m] = month.split('-').map(Number);
      const last = new Date(Date.UTC(y, m, 0)); // day 0 of next month = last day of this month
      return {
        from: `${month}-01`,
        to: formatDateOnly(last),
        label: `${MONTH_NAMES[m - 1]} ${y}`,
      };
    }
    case 'year': {
      const year = q.year ?? today.slice(0, 4);
      if (!YEAR_RE.test(year))
        throw new BadRequestException('year must be YYYY');
      return { from: `${year}-01-01`, to: `${year}-12-31`, label: year };
    }
    case 'term': {
      const year = q.year ?? String(termStartYear(today));
      if (!YEAR_RE.test(year))
        throw new BadRequestException(
          'year must be YYYY (the year the term starts)',
        );
      const { from, to } = termRange(Number(year));
      return { from, to, label: `Term ${termLabel(Number(year))}` };
    }
    case 'semester': {
      if (!q.semesterId)
        throw new BadRequestException('period=semester needs semesterId');
      if (!semester) throw new BadRequestException('semesterId does not exist');
      return {
        from: formatDateOnly(semester.startDate),
        to: formatDateOnly(semester.endDate),
        label: semester.label,
      };
    }
    case 'custom': {
      if (!q.dateFrom || !q.dateTo)
        throw new BadRequestException(
          'period=custom needs dateFrom and dateTo',
        );
      if (!isValidDateOnly(q.dateFrom) || !isValidDateOnly(q.dateTo)) {
        throw new BadRequestException('dateFrom and dateTo must be YYYY-MM-DD');
      }
      if (q.dateFrom > q.dateTo)
        throw new BadRequestException('dateFrom must be on or before dateTo');
      return {
        from: q.dateFrom,
        to: q.dateTo,
        label: `${q.dateFrom} – ${q.dateTo}`,
      };
    }
  }
}

/** Range bounds as the Date values Prisma uses for @db.Date filters. */
export function rangeFilter(r: PnlRange): { gte: Date; lte: Date } {
  return { gte: parseDateOnly(r.from), lte: parseDateOnly(r.to) };
}
