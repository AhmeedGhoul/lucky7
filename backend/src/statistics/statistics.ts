import { ExchangeCategory, Prisma } from '@prisma/client';
import type { PnlReport } from '../reports/pnl-report';

const ZERO = new Prisma.Decimal(0);

export interface RankedAccount {
  name: string;
  amount: string;
  /** Share of the section total, in % with one decimal ("42.5"). */
  share: string;
}

/** Pure: the top `n` accounts of a P&L, income side or cost side, biggest first. */
export function topAccounts(
  report: PnlReport,
  side: 'income' | 'costs',
  n = 5,
): RankedAccount[] {
  const sections =
    side === 'income' ? [report.revenue] : Object.values(report.costs);
  const rows = sections
    .flatMap((s) => s.groups.flatMap((g) => g.accounts))
    .map((a) => ({ name: a.name, amount: new Prisma.Decimal(a.amount) }))
    .filter((a) => a.amount.greaterThan(0));
  const total = rows.reduce((s, r) => s.plus(r.amount), ZERO);
  return rows
    .sort(
      (a, b) => b.amount.comparedTo(a.amount) || a.name.localeCompare(b.name),
    )
    .slice(0, n)
    .map((r) => ({
      name: r.name,
      amount: r.amount.toFixed(3),
      share: percent(r.amount, total),
    }));
}

/** "42.5" — or null when there is nothing to divide by. */
export function percent(part: Prisma.Decimal, whole: Prisma.Decimal): string {
  if (whole.isZero()) return '0.0';
  return part.dividedBy(whole).times(100).toFixed(1);
}

export interface CategoryStats {
  category: ExchangeCategory;
  participants: number;
  expected: string;
  collected: string;
  outstanding: string;
  /** collected ÷ expected × 100, one decimal; null when nothing is expected yet. */
  collectionRate: string | null;
}

/** Pure: participants, money due and collected per exchange product. */
export function exchangeByCategory(
  rows: readonly {
    category: ExchangeCategory | null;
    expected: Prisma.Decimal | null;
    paid: Prisma.Decimal;
  }[],
): CategoryStats[] {
  const order: ExchangeCategory[] = [
    'OGV',
    'OGTA',
    'OGTE',
    'IGV',
    'IGTA',
    'IGTE',
  ];
  return order
    .map((category) => {
      const mine = rows.filter((r) => r.category === category);
      const expected = mine.reduce((s, r) => s.plus(r.expected ?? 0), ZERO);
      const collected = mine.reduce((s, r) => s.plus(r.paid), ZERO);
      return {
        category,
        participants: mine.length,
        expected: expected.toFixed(3),
        collected: collected.toFixed(3),
        outstanding: Prisma.Decimal.max(expected.minus(collected), 0).toFixed(
          3,
        ),
        collectionRate: expected.isZero() ? null : percent(collected, expected),
      };
    })
    .filter((c) => c.participants > 0);
}

/** Pure: best and worst month by net result (null when no month has activity). */
export function bestAndWorst(
  months: readonly {
    month: string;
    net: string;
    income: string;
    expenses: string;
  }[],
) {
  const active = months.filter(
    (m) =>
      !new Prisma.Decimal(m.income).isZero() ||
      !new Prisma.Decimal(m.expenses).isZero(),
  );
  if (active.length === 0) return { best: null, worst: null };
  const byNet = [...active].sort((a, b) =>
    new Prisma.Decimal(b.net).comparedTo(a.net),
  );
  return { best: byNet[0].month, worst: byNet[byNet.length - 1].month };
}

/** Pure: per-month averages over the given months. */
export function averages(
  months: readonly { income: string; expenses: string; net: string }[],
) {
  const n = months.length || 1;
  const avg = (k: 'income' | 'expenses' | 'net') =>
    months
      .reduce((s, m) => s.plus(m[k]), ZERO)
      .dividedBy(n)
      .toFixed(3);
  return { income: avg('income'), expenses: avg('expenses'), net: avg('net') };
}
