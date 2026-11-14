import { AccountClassification as C, Prisma } from '@prisma/client';
import {
  accountStatus,
  buildBudgetReport,
  MonthAmounts,
  monthWeights,
} from './budget-report';
import {
  monthsBetween,
  semesterFor,
  termLabel,
  termRange,
  termStartYear,
} from './term';

const d = (v: string) => new Prisma.Decimal(v);
const amounts = (rows: Record<string, Record<string, string>>): MonthAmounts =>
  new Map(
    Object.entries(rows).map(([id, byMonth]) => [
      id,
      new Map(Object.entries(byMonth).map(([m, v]) => [m, d(v)])),
    ]),
  );

const MONTHS = ['2027-02', '2027-03', '2027-04'];
const accounts = [
  {
    id: 'rev',
    name: 'LC | Direct Revenue: iGV Partner Fee',
    classification: C.REVENUE,
  },
  {
    id: 'ogv',
    name: 'LC | Direct Revenue: oGV Program Fee',
    classification: C.REVENUE,
  },
  {
    id: 'office',
    name: 'LC | Overhead Costs: (Office)',
    classification: C.OVERHEAD,
  },
  { id: 'bank', name: 'LC | Bank Fees', classification: C.EXPENSE },
  { id: 'misc', name: 'LC | Miscellaneous Costs', classification: C.EXPENSE },
  { id: 'unused', name: 'LC | Taxes', classification: C.EXPENSE },
];

describe('terms (pure)', () => {
  it('a term runs from 1 February to 31 January', () => {
    expect(termStartYear('2027-01-31')).toBe(2026);
    expect(termStartYear('2027-02-01')).toBe(2027);
    expect(termLabel(2026)).toBe('2026.27');
    expect(termRange(2026)).toEqual({ from: '2026-02-01', to: '2027-01-31' });
  });

  it("a budget's months give its semester", () => {
    expect(semesterFor(['2026-02', '2026-08'])).toEqual({
      label: 'Semester 1 2026.27',
      startDate: '2026-02-01',
      endDate: '2026-08-31',
    });
    expect(semesterFor(['2026-09', '2027-01']).label).toBe(
      'Semester 2 2026.27',
    );
    expect(monthsBetween('2026-11-15', '2027-02-01')).toEqual([
      '2026-11',
      '2026-12',
      '2027-01',
      '2027-02',
    ]);
  });
});

describe('budget vs actual (pure)', () => {
  it('"so far": past months fully, this month up to today, later months not at all', () => {
    const w = monthWeights(MONTHS, '2027-03-14');
    expect(w.get('2027-02')!.toString()).toBe('1');
    expect(w.get('2027-03')!.toFixed(3)).toBe('0.452'); // 14 of 31 days
    expect(w.get('2027-04')!.toString()).toBe('0');
  });

  it('statuses for revenue and costs', () => {
    expect(accountStatus(C.REVENUE, d('1000'), d('500'), d('1000'))).toBe(
      'REACHED',
    );
    expect(accountStatus(C.REVENUE, d('1000'), d('500'), d('300'))).toBe(
      'BEHIND',
    );
    expect(accountStatus(C.REVENUE, d('1000'), d('500'), d('600'))).toBe(
      'AHEAD',
    );
    expect(accountStatus(C.REVENUE, d('1000'), d('500'), d('450'))).toBe(
      'ON_TRACK',
    );
    expect(accountStatus(C.EXPENSE, d('100'), d('50'), d('120'))).toBe('OVER');
    expect(accountStatus(C.EXPENSE, d('100'), d('50'), d('95'))).toBe('NEAR');
    expect(accountStatus(C.EXPENSE, d('100'), d('50'), d('60'))).toBe('FAST');
    expect(accountStatus(C.EXPENSE, d('100'), d('50'), d('40'))).toBe(
      'ON_TRACK',
    );
    expect(accountStatus(C.EXPENSE, d('0'), d('0'), d('10'))).toBe('UNPLANNED');
    expect(accountStatus(C.EXPENSE, d('0'), d('0'), d('0'))).toBe('NO_PLAN');
  });

  const report = () =>
    buildBudgetReport({
      months: MONTHS,
      today: '2027-04-30', // the whole semester counts
      accounts,
      planned: amounts({
        rev: { '2027-02': '1000', '2027-03': '1000', '2027-04': '1000' },
        ogv: { '2027-02': '500' },
        office: { '2027-02': '100', '2027-03': '100', '2027-04': '100' },
        bank: { '2027-02': '50' },
      }),
      actual: amounts({
        rev: { '2027-02': '400', '2027-03': '600' },
        ogv: { '2027-02': '600' },
        office: { '2027-02': '350' },
        bank: { '2027-03': '10' },
        misc: { '2027-04': '20' },
      }),
    });

  it('per account and in total: planned, so far, actual, variance and %', () => {
    const r = report();
    expect(r.elapsedPercent).toBe('100');
    expect(r.accounts.map((a) => a.id)).toEqual([
      'rev',
      'ogv',
      'office',
      'bank',
      'misc',
    ]); // no "unused"
    expect(r.accounts[0]).toMatchObject({
      planned: '3000.000',
      actual: '1000.000',
      variance: '-2000.000',
      execution: '33.3',
      status: 'BEHIND',
    });
    expect(r.accounts[2]).toMatchObject({
      planned: '300.000',
      actual: '350.000',
      status: 'OVER',
    });
    expect(r.totals.revenue).toEqual({
      planned: '3500.000',
      plannedToDate: '3500.000',
      actual: '1600.000',
    });
    expect(r.totals.costs).toEqual({
      planned: '350.000',
      plannedToDate: '350.000',
      actual: '380.000',
    });
    expect(r.totals.net.actual).toBe('1220.000');
    expect(r.monthly[0]).toEqual({
      month: '2027-02',
      plannedRevenue: '1500.000',
      actualRevenue: '1000.000',
      plannedCosts: '150.000',
      actualCosts: '350.000',
    });
  });

  it('advice: alerts first, then warnings, then good news, in plain words', () => {
    const kinds = report().advice.map((a) => [a.tone, a.kind]);
    expect(kinds).toEqual([
      ['alert', 'BUDGET_OVER'],
      ['warning', 'BUDGET_REVENUE_BEHIND'],
      ['warning', 'BUDGET_UNPLANNED'],
      ['warning', 'BUDGET_REVENUE_LOW'],
      ['good', 'BUDGET_REACHED'],
    ]);
    const over = report().advice[0];
    expect(over.title).toBe('Over budget: Overhead Costs: (Office)');
    expect(over.body).toContain('50.000 TND too much');
  });

  it('good job when costs stay under plan; beware when heading for a deficit', () => {
    const r = buildBudgetReport({
      months: MONTHS,
      today: '2027-02-28',
      accounts,
      planned: amounts({
        rev: { '2027-02': '100', '2027-03': '100', '2027-04': '100' },
        office: { '2027-02': '50', '2027-03': '200', '2027-04': '50' },
      }),
      actual: amounts({
        rev: { '2027-02': '50' },
        office: { '2027-02': '20' },
      }),
    });
    const kinds = r.advice.map((a) => a.kind);
    expect(kinds).toContain('BUDGET_COSTS_GOOD');
    expect(kinds).toContain('BUDGET_DEFICIT_AHEAD'); // 30 now + (0 − 50) still to come
  });
});
