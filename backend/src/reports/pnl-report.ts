import { AccountClassification as C, Prisma } from '@prisma/client';
import type { PnlRange } from './pnl-range';

const ZERO = new Prisma.Decimal(0);

/** Cost sections, in the order the P&L shows them. */
export const COST_SECTIONS = [
  [C.DIRECT_COST, 'Direct costs'],
  [C.EXPENSE, 'Expenses'],
  [C.OVERHEAD, 'Overhead'],
  [C.AFFILIATION_FEE, 'Affiliation fees'],
  [C.LOSS, 'Losses'],
] as const;
type CostClass = (typeof COST_SECTIONS)[number][0];

export interface PnlAccountInfo {
  id: string;
  name: string;
  classification: C;
  parentId: string | null;
  sortOrder: number;
  isPostable: boolean;
}

/** Debit/credit sums per account, straight from journal_lines. */
export interface PnlLineSum {
  accountId: string;
  debit: Prisma.Decimal;
  credit: Prisma.Decimal;
}

export interface PnlAccountRow {
  id: string;
  name: string;
  amount: string;
}
export interface PnlGroup {
  /** The group node's id, or the account's own id for top-level accounts. */
  id: string;
  name: string;
  total: string;
  accounts: PnlAccountRow[];
}
export interface PnlSection {
  total: string;
  groups: PnlGroup[];
}

export interface PnlReport {
  range: PnlRange;
  revenue: PnlSection;
  contraRevenue: PnlSection;
  netRevenue: string;
  costs: Record<CostClass, PnlSection & { label: string }>;
  totalExpenses: string;
  net: string;
  result: 'SURPLUS' | 'DEFICIT' | 'BREAK_EVEN';
}

/** Natural sign: revenue grows with credits; contra-revenue and costs grow with debits. */
export function signedAmount(
  classification: C,
  debit: Prisma.Decimal,
  credit: Prisma.Decimal,
): Prisma.Decimal {
  return classification === C.REVENUE
    ? credit.minus(debit)
    : debit.minus(credit);
}

/**
 * Pure: builds the §9.1 P&L from per-account line sums.
 * `accounts` must contain every P&L account and the group nodes (non-postable parents);
 * anything that is not a P&L account (cash, control) is ignored, so it can never appear.
 */
export function buildPnlReport(
  range: PnlRange,
  sums: PnlLineSum[],
  accounts: PnlAccountInfo[],
  opts: { includeZero?: boolean } = {},
): PnlReport {
  const byId = new Map(accounts.map((a) => [a.id, a]));
  const amountOf = new Map<string, Prisma.Decimal>();
  for (const s of sums) {
    const a = byId.get(s.accountId);
    if (!a || !a.isPostable) continue;
    amountOf.set(
      s.accountId,
      (amountOf.get(s.accountId) ?? ZERO).plus(
        signedAmount(a.classification, s.debit, s.credit),
      ),
    );
  }

  const section = (classes: C[]): PnlSection => {
    const rows = accounts
      .filter((a) => a.isPostable && classes.includes(a.classification))
      .filter((a) => opts.includeZero || !(amountOf.get(a.id) ?? ZERO).isZero())
      .sort((x, y) => x.sortOrder - y.sortOrder);

    const groups = new Map<
      string,
      { group: PnlGroup; sortOrder: number; total: Prisma.Decimal }
    >();
    for (const a of rows) {
      const parent = a.parentId ? byId.get(a.parentId) : undefined;
      const key = parent?.id ?? a.id;
      const entry = groups.get(key) ?? {
        group: {
          id: key,
          name: parent?.name ?? a.name,
          total: '0.000',
          accounts: [],
        },
        sortOrder: parent?.sortOrder ?? a.sortOrder,
        total: ZERO,
      };
      const amount = amountOf.get(a.id) ?? ZERO;
      entry.group.accounts.push({
        id: a.id,
        name: a.name,
        amount: amount.toFixed(3),
      });
      entry.total = entry.total.plus(amount);
      groups.set(key, entry);
    }

    const ordered = [...groups.values()].sort(
      (x, y) => x.sortOrder - y.sortOrder,
    );
    const total = ordered.reduce((s, g) => s.plus(g.total), ZERO);
    return {
      total: total.toFixed(3),
      groups: ordered.map((g) => ({ ...g.group, total: g.total.toFixed(3) })),
    };
  };

  const revenue = section([C.REVENUE]);
  const contraRevenue = section([C.CONTRA_REVENUE]);
  const netRevenue = new Prisma.Decimal(revenue.total).minus(
    contraRevenue.total,
  );

  const costs = Object.fromEntries(
    COST_SECTIONS.map(([cls, label]) => [cls, { label, ...section([cls]) }]),
  ) as PnlReport['costs'];
  const totalExpenses = COST_SECTIONS.reduce(
    (s, [cls]) => s.plus(costs[cls].total),
    ZERO,
  );
  const net = netRevenue.minus(totalExpenses);

  return {
    range,
    revenue,
    contraRevenue,
    netRevenue: netRevenue.toFixed(3),
    costs,
    totalExpenses: totalExpenses.toFixed(3),
    net: net.toFixed(3),
    result: net.isZero()
      ? 'BREAK_EVEN'
      : net.isPositive()
        ? 'SURPLUS'
        : 'DEFICIT',
  };
}
