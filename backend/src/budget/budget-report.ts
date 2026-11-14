import { AccountClassification as C, Prisma } from '@prisma/client';

/**
 * Pure: the semester budget compared with what really happened (spec §10, V25). Planned
 * amounts come from the budget; actual amounts from the journal (Done records only), in each
 * account's natural sign. "Planned so far" counts the months already past and the current month
 * up to today, so a budget is judged fairly in the middle of a semester.
 */
const ZERO = new Prisma.Decimal(0);
const D = (v: Prisma.Decimal.Value) => new Prisma.Decimal(v);

export type AccountStatus =
  | 'NO_PLAN'
  | 'ON_TRACK'
  | 'AHEAD'
  | 'REACHED'
  | 'BEHIND'
  | 'NEAR'
  | 'FAST'
  | 'OVER'
  | 'UNPLANNED';

export type AdviceTone = 'alert' | 'warning' | 'good';

export interface Advice {
  /** Stable while the situation lasts ("budget-over-<account>"). */
  id: string;
  kind: string;
  tone: AdviceTone;
  title: string;
  body: string;
  accountId?: string;
}

export interface BudgetAccountInfo {
  id: string;
  name: string;
  classification: C;
}

/** Per account: "YYYY-MM" → amount. */
export type MonthAmounts = Map<string, Map<string, Prisma.Decimal>>;

/** Thresholds, in one place. */
export const NEAR_LIMIT = D('0.9'); // a cost at 90% of its semester budget
export const FAST_PACE = D('1.15'); // a cost 15% above the plan so far
export const BEHIND_PACE = D('0.8'); // revenue under 80% of the plan so far

const REVENUE = C.REVENUE;
const CONTRA = C.CONTRA_REVENUE;
export const COST_CLASSES: C[] = [
  C.DIRECT_COST,
  C.EXPENSE,
  C.OVERHEAD,
  C.AFFILIATION_FEE,
  C.LOSS,
];

const tnd = (d: Prisma.Decimal) => `${d.toFixed(3)} TND`;
const pct = (part: Prisma.Decimal, whole: Prisma.Decimal) =>
  whole.isZero()
    ? null
    : part.div(whole).mul(100).toDecimalPlaces(1).toString();

/** How much of each month counts as "so far" on [today] (YYYY-MM-DD): 1, a fraction, or 0. */
export function monthWeights(
  months: string[],
  today: string,
): Map<string, Prisma.Decimal> {
  const current = today.slice(0, 7);
  const day = Number(today.slice(8, 10));
  return new Map(
    months.map((m) => {
      if (m < current) return [m, D(1)];
      if (m > current) return [m, ZERO];
      const [y, mo] = m.split('-').map(Number);
      const days = new Date(Date.UTC(y, mo, 0)).getUTCDate();
      return [m, D(day).div(days)];
    }),
  );
}

export function accountStatus(
  classification: C,
  planned: Prisma.Decimal,
  plannedToDate: Prisma.Decimal,
  actual: Prisma.Decimal,
): AccountStatus {
  if (classification === REVENUE) {
    if (planned.isZero()) return 'NO_PLAN';
    if (actual.greaterThanOrEqualTo(planned)) return 'REACHED';
    if (
      plannedToDate.greaterThan(0) &&
      actual.lessThan(plannedToDate.mul(BEHIND_PACE))
    )
      return 'BEHIND';
    if (
      actual.greaterThanOrEqualTo(plannedToDate) &&
      plannedToDate.greaterThan(0)
    )
      return 'AHEAD';
    return 'ON_TRACK';
  }
  // Costs and refunds/discounts: spending against a limit.
  if (planned.isZero()) return actual.greaterThan(0) ? 'UNPLANNED' : 'NO_PLAN';
  if (actual.greaterThan(planned)) return 'OVER';
  if (actual.greaterThanOrEqualTo(planned.mul(NEAR_LIMIT))) return 'NEAR';
  if (
    plannedToDate.greaterThan(0) &&
    actual.greaterThan(plannedToDate.mul(FAST_PACE))
  )
    return 'FAST';
  return 'ON_TRACK';
}

export interface Figures {
  planned: string;
  plannedToDate: string;
  actual: string;
}

export interface BudgetReport {
  months: string[];
  /** How far into the semester we are (0–100). */
  elapsedPercent: string;
  accounts: (BudgetAccountInfo &
    Figures & {
      /** Revenue: actual − planned so far. Costs: planned so far − actual (positive = good). */
      variance: string;
      execution: string | null;
      status: AccountStatus;
      monthly: { month: string; planned: string; actual: string }[];
    })[];
  totals: { revenue: Figures; costs: Figures; net: Figures };
  monthly: {
    month: string;
    plannedRevenue: string;
    actualRevenue: string;
    plannedCosts: string;
    actualCosts: string;
  }[];
  advice: Advice[];
}

export function buildBudgetReport(input: {
  months: string[];
  today: string;
  accounts: BudgetAccountInfo[];
  planned: MonthAmounts;
  actual: MonthAmounts;
}): BudgetReport {
  const { months, today } = input;
  const weights = monthWeights(months, today);
  const at = (m: MonthAmounts, id: string, month: string) =>
    m.get(id)?.get(month) ?? ZERO;
  const sum = (xs: Prisma.Decimal[]) => xs.reduce((s, x) => s.plus(x), ZERO);

  const rows = input.accounts
    .map((a) => {
      const monthly = months.map((m) => ({
        month: m,
        planned: at(input.planned, a.id, m),
        actual: at(input.actual, a.id, m),
      }));
      const planned = sum(monthly.map((x) => x.planned));
      const plannedToDate = sum(
        monthly.map((x) => x.planned.mul(weights.get(x.month)!)),
      );
      const actual = sum(monthly.map((x) => x.actual));
      return { a, monthly, planned, plannedToDate, actual };
    })
    .filter((r) => !r.planned.isZero() || !r.actual.isZero());

  const group = (classes: C[]) =>
    rows.filter((r) => classes.includes(r.a.classification));
  const totalOf = (rs: typeof rows) => ({
    planned: sum(rs.map((r) => r.planned)),
    plannedToDate: sum(rs.map((r) => r.plannedToDate)),
    actual: sum(rs.map((r) => r.actual)),
  });
  const gross = totalOf(group([REVENUE]));
  const contra = totalOf(group([CONTRA]));
  const revenue = {
    planned: gross.planned.minus(contra.planned),
    plannedToDate: gross.plannedToDate.minus(contra.plannedToDate),
    actual: gross.actual.minus(contra.actual),
  };
  const costs = totalOf(group(COST_CLASSES));
  const net = {
    planned: revenue.planned.minus(costs.planned),
    plannedToDate: revenue.plannedToDate.minus(costs.plannedToDate),
    actual: revenue.actual.minus(costs.actual),
  };
  const fig = (f: {
    planned: Prisma.Decimal;
    plannedToDate: Prisma.Decimal;
    actual: Prisma.Decimal;
  }) => ({
    planned: f.planned.toFixed(3),
    plannedToDate: f.plannedToDate.toFixed(3),
    actual: f.actual.toFixed(3),
  });

  const accounts = rows.map((r) => {
    const status = accountStatus(
      r.a.classification,
      r.planned,
      r.plannedToDate,
      r.actual,
    );
    const variance =
      r.a.classification === REVENUE
        ? r.actual.minus(r.plannedToDate)
        : r.plannedToDate.minus(r.actual);
    return {
      ...r.a,
      ...fig(r),
      variance: variance.toFixed(3),
      execution: pct(r.actual, r.planned),
      status,
      monthly: r.monthly.map((x) => ({
        month: x.month,
        planned: x.planned.toFixed(3),
        actual: x.actual.toFixed(3),
      })),
    };
  });

  const monthly = months.map((m) => {
    const of = (classes: C[], src: MonthAmounts) =>
      sum(group(classes).map((r) => at(src, r.a.id, m)));
    return {
      month: m,
      plannedRevenue: of([REVENUE], input.planned)
        .minus(of([CONTRA], input.planned))
        .toFixed(3),
      actualRevenue: of([REVENUE], input.actual)
        .minus(of([CONTRA], input.actual))
        .toFixed(3),
      plannedCosts: of(COST_CLASSES, input.planned).toFixed(3),
      actualCosts: of(COST_CLASSES, input.actual).toFixed(3),
    };
  });

  const totalWeight = sum([...weights.values()]);
  return {
    months,
    elapsedPercent:
      months.length === 0
        ? '0'
        : totalWeight.div(months.length).mul(100).toDecimalPlaces(0).toString(),
    accounts,
    totals: { revenue: fig(revenue), costs: fig(costs), net: fig(net) },
    monthly,
    advice: budgetAdvice({
      accounts: rows.map((r) => ({
        info: r.a,
        planned: r.planned,
        plannedToDate: r.plannedToDate,
        actual: r.actual,
      })),
      revenue,
      costs,
      net,
    }),
  };
}

interface Totals {
  planned: Prisma.Decimal;
  plannedToDate: Prisma.Decimal;
  actual: Prisma.Decimal;
}

/**
 * Pure: plain-words advice, most urgent first. Account advice names the account; summaries
 * cover revenue, costs and where the semester is heading at this pace.
 */
export function budgetAdvice(input: {
  accounts: {
    info: BudgetAccountInfo;
    planned: Prisma.Decimal;
    plannedToDate: Prisma.Decimal;
    actual: Prisma.Decimal;
  }[];
  revenue: Totals;
  costs: Totals;
  net: Totals;
}): Advice[] {
  const out: Advice[] = [];
  const short = (name: string) => name.replace(/^LC \| /, '');
  for (const r of input.accounts) {
    const id = r.info.id;
    const name = short(r.info.name);
    switch (
      accountStatus(r.info.classification, r.planned, r.plannedToDate, r.actual)
    ) {
      case 'OVER':
        out.push({
          id: `budget-over-${id}`,
          kind: 'BUDGET_OVER',
          tone: 'alert',
          title: `Over budget: ${name}`,
          body: `${tnd(r.actual)} spent for ${tnd(r.planned)} planned this semester: ${tnd(r.actual.minus(r.planned))} too much.`,
          accountId: id,
        });
        break;
      case 'UNPLANNED':
        out.push({
          id: `budget-unplanned-${id}`,
          kind: 'BUDGET_UNPLANNED',
          tone: 'warning',
          title: `Spent with no budget: ${name}`,
          body: `${tnd(r.actual)} spent on an account with nothing planned. Add it to the budget or move the cost.`,
          accountId: id,
        });
        break;
      case 'NEAR':
        out.push({
          id: `budget-near-${id}`,
          kind: 'BUDGET_NEAR',
          tone: 'warning',
          title: `Close to the limit: ${name}`,
          body: `${tnd(r.actual)} of ${tnd(r.planned)} used. Only ${tnd(r.planned.minus(r.actual))} left for the semester.`,
          accountId: id,
        });
        break;
      case 'FAST':
        out.push({
          id: `budget-fast-${id}`,
          kind: 'BUDGET_FAST',
          tone: 'warning',
          title: `Spending faster than planned: ${name}`,
          body: `${tnd(r.actual)} spent; the plan expected ${tnd(r.plannedToDate)} by now.`,
          accountId: id,
        });
        break;
      case 'BEHIND':
        out.push({
          id: `budget-behind-${id}`,
          kind: 'BUDGET_REVENUE_BEHIND',
          tone: 'warning',
          title: `Revenue behind plan: ${name}`,
          body: `${tnd(r.actual)} received; the plan expected ${tnd(r.plannedToDate)} by now. ${tnd(r.plannedToDate.minus(r.actual))} to catch up.`,
          accountId: id,
        });
        break;
      case 'REACHED':
        out.push({
          id: `budget-reached-${id}`,
          kind: 'BUDGET_REACHED',
          tone: 'good',
          title: `Target reached: ${name}`,
          body: `${tnd(r.actual)} received for ${tnd(r.planned)} planned this semester. Well done.`,
          accountId: id,
        });
        break;
      default:
        break;
    }
  }

  const { revenue, costs, net } = input;
  if (costs.plannedToDate.greaterThan(0)) {
    if (costs.actual.lessThanOrEqualTo(costs.plannedToDate))
      out.push({
        id: 'budget-costs-good',
        kind: 'BUDGET_COSTS_GOOD',
        tone: 'good',
        title: 'Good job: costs are under control',
        body: `${tnd(costs.actual)} spent; the plan allowed ${tnd(costs.plannedToDate)} by now.`,
      });
    else if (costs.actual.greaterThan(costs.plannedToDate.mul(FAST_PACE)))
      out.push({
        id: 'budget-costs-high',
        kind: 'BUDGET_COSTS_HIGH',
        tone: 'warning',
        title: 'Costs are above plan',
        body: `${tnd(costs.actual)} spent; the plan allowed ${tnd(costs.plannedToDate)} by now.`,
      });
  }
  if (revenue.plannedToDate.greaterThan(0)) {
    if (revenue.actual.greaterThanOrEqualTo(revenue.plannedToDate))
      out.push({
        id: 'budget-revenue-good',
        kind: 'BUDGET_REVENUE_GOOD',
        tone: 'good',
        title: 'Revenue is on track',
        body: `${tnd(revenue.actual)} received; the plan expected ${tnd(revenue.plannedToDate)} by now.`,
      });
    else if (revenue.actual.lessThan(revenue.plannedToDate.mul(BEHIND_PACE)))
      out.push({
        id: 'budget-revenue-low',
        kind: 'BUDGET_REVENUE_LOW',
        tone: 'warning',
        title: 'You did not get the revenue you planned',
        body: `${tnd(revenue.actual)} received; the plan expected ${tnd(revenue.plannedToDate)} by now.`,
      });
  }
  // Where the semester ends if the rest goes as planned.
  const projected = net.actual.plus(net.planned.minus(net.plannedToDate));
  if (projected.isNegative() && !net.planned.isNegative())
    out.push({
      id: 'budget-deficit-ahead',
      kind: 'BUDGET_DEFICIT_AHEAD',
      tone: 'warning',
      title: 'Beware: the semester is heading for a deficit',
      body: `At this pace it ends at ${tnd(projected)} instead of the ${tnd(net.planned)} planned.`,
    });

  const rank: Record<AdviceTone, number> = { alert: 0, warning: 1, good: 2 };
  return out
    .map((a, i) => ({ a, i }))
    .sort((x, y) => rank[x.a.tone] - rank[y.a.tone] || x.i - y.i)
    .map(({ a }) => a);
}
