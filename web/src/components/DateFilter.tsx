import { CalendarRange, ChevronLeft, ChevronRight } from 'lucide-react';
import { addMonths, fmtMonth, monthIso, todayIso } from '../lib/dates';
import { clsx } from './ui';

/**
 * V41: one date filter for every list (Transactions, Operations…): quick presets, a month you can
 * step through, or any custom range. It always resolves to an inclusive from/to pair of days.
 */
export type DatePreset = 'all' | 'today' | 'week' | 'month' | 'last_month' | 'term' | 'last_term' | 'pick_month' | 'custom';

export interface DateValue {
  preset: DatePreset;
  /** For pick_month: "YYYY-MM". */
  month: string;
  /** For custom: "YYYY-MM-DD". */
  from: string;
  to: string;
}

const pad = (n: number) => String(n).padStart(2, '0');
const iso = (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
const monthEnd = (m: string) => {
  const [y, mo] = m.split('-').map(Number);
  return iso(new Date(y, mo, 0));
};

/** V42: the AIESEC term containing a day runs 1 February → 31 January; returns its start year. */
export function termStartYear(day: string): number {
  const y = Number(day.slice(0, 4));
  return Number(day.slice(5, 7)) >= 2 ? y : y - 1;
}
export const termLabel = (y: number) => `${y}.${String(y + 1).slice(2)}`;
export const termRange = (y: number) => ({ from: `${y}-02-01`, to: `${y + 1}-01-31` });

/** The inclusive range a filter means, or nulls for "all dates". */
export function resolveRange(v: DateValue): { from: string | null; to: string | null } {
  const today = todayIso();
  switch (v.preset) {
    case 'today':
      return { from: today, to: today };
    case 'week': {
      const d = new Date();
      const monday = new Date(d.getFullYear(), d.getMonth(), d.getDate() - ((d.getDay() + 6) % 7));
      return { from: iso(monday), to: today };
    }
    case 'month':
      return { from: `${monthIso()}-01`, to: monthEnd(monthIso()) };
    case 'last_month': {
      const m = addMonths(monthIso(), -1);
      return { from: `${m}-01`, to: monthEnd(m) };
    }
    case 'term':
      return termRange(termStartYear(today));
    case 'last_term':
      return termRange(termStartYear(today) - 1);
    case 'pick_month':
      return v.month ? { from: `${v.month}-01`, to: monthEnd(v.month) } : { from: null, to: null };
    case 'custom':
      return { from: v.from || null, to: v.to || null };
    default:
      return { from: null, to: null };
  }
}

/** Every month (YYYY-MM) a range touches, oldest first (at most 24). */
export function monthsIn(from: string | null, to: string | null): string[] {
  if (!from || !to || from > to) return [];
  const out: string[] = [];
  for (let m = from.slice(0, 7); m <= to.slice(0, 7) && out.length < 24; m = addMonths(m, 1)) out.push(m);
  return out;
}

export function isFiltered(v: DateValue) {
  return v.preset !== 'all';
}

const LABEL: Record<DatePreset, string> = {
  all: 'All dates',
  today: 'Today',
  week: 'This week',
  month: 'This month',
  last_month: 'Last month',
  term: `This term (${termLabel(termStartYear(todayIso()))})`,
  last_term: `Last term (${termLabel(termStartYear(todayIso()) - 1)})`,
  pick_month: 'A month…',
  custom: 'Custom range…',
};

export default function DateFilter({ value, onChange }: { value: DateValue; onChange: (v: Partial<DateValue>) => void }) {
  const month = value.month || monthIso();
  return (
    <div className="flex flex-wrap items-center gap-2">
      <div className="relative">
        <CalendarRange className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
        <select
          className="input w-auto py-2 pl-9"
          value={value.preset}
          onChange={(e) => {
            const preset = e.target.value as DatePreset;
            onChange({ preset, ...(preset === 'pick_month' && !value.month ? { month: monthIso() } : {}) });
          }}
          aria-label="Dates"
        >
          {(Object.keys(LABEL) as DatePreset[]).map((p) => (
            <option key={p} value={p}>
              {LABEL[p]}
            </option>
          ))}
        </select>
      </div>
      {value.preset === 'pick_month' && (
        <div className="flex items-center gap-1 rounded-xl border-[1.5px] border-line/25 bg-card p-1">
          <button className="rounded-lg p-1.5 hover:bg-sunken" onClick={() => onChange({ month: addMonths(month, -1) })} aria-label="Previous month">
            <ChevronLeft className="h-4 w-4" />
          </button>
          <span className="min-w-[124px] text-center text-sm font-bold">{fmtMonth(month)}</span>
          <button className="rounded-lg p-1.5 hover:bg-sunken disabled:opacity-30" disabled={month >= monthIso()} onClick={() => onChange({ month: addMonths(month, 1) })} aria-label="Next month">
            <ChevronRight className="h-4 w-4" />
          </button>
        </div>
      )}
      {value.preset === 'custom' && (
        <div className="flex items-center gap-2">
          <input type="date" className={clsx('input w-auto py-2', value.from && value.to && value.from > value.to && 'border-expense')} value={value.from} max={value.to || undefined} onChange={(e) => onChange({ from: e.target.value })} aria-label="From" />
          <span className="text-sm text-muted">to</span>
          <input type="date" className="input w-auto py-2" value={value.to} min={value.from || undefined} onChange={(e) => onChange({ to: e.target.value })} aria-label="To" />
        </div>
      )}
    </div>
  );
}
