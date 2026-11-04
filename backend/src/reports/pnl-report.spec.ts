import { AccountClassification as C, Prisma } from '@prisma/client';
import { buildPnlReport, PnlAccountInfo, PnlLineSum } from './pnl-report';

const range = { from: '2026-11-01', to: '2026-11-30', label: 'November 2026' };
const d = (n: string) => new Prisma.Decimal(n);

let order = 0;
const acc = (
  id: string,
  classification: C,
  parentId: string | null = null,
  isPostable = true,
): PnlAccountInfo => ({
  id,
  name: id,
  classification,
  parentId,
  sortOrder: order++,
  isPostable,
});

const accounts: PnlAccountInfo[] = [
  acc('G:Direct Revenue', C.REVENUE, null, false),
  acc('G:Overhead', C.OVERHEAD, null, false),
  acc('iGV Partner Fee', C.REVENUE, 'G:Direct Revenue'),
  acc('iGV Refunds', C.CONTRA_REVENUE, 'G:Direct Revenue'),
  acc('Miscellaneous Revenue', C.REVENUE),
  acc('Office', C.OVERHEAD, 'G:Overhead'),
  acc('HR', C.OVERHEAD, 'G:Overhead'),
  acc('Bank Fees', C.EXPENSE),
  acc('Cash Shortage', C.LOSS),
  acc('Bank 1', C.ASSET_CASH),
  acc('Owed to members', C.CONTROL),
];

const sum = (accountId: string, debit: string, credit: string): PnlLineSum => ({
  accountId,
  debit: d(debit),
  credit: d(credit),
});

describe('buildPnlReport', () => {
  const report = buildPnlReport(
    range,
    [
      sum('iGV Partner Fee', '0', '500'),
      sum('Miscellaneous Revenue', '10', '60'), // 50 net (a reversal of 10 inside)
      sum('iGV Refunds', '30', '0'),
      sum('Office', '100', '0'),
      sum('HR', '20', '0'),
      sum('Bank Fees', '5', '0'),
      sum('Cash Shortage', '50', '0'),
      sum('Bank 1', '999', '0'), // must be ignored: not a P&L account
      sum('Owed to members', '0', '999'),
    ],
    accounts,
  );

  it('groups accounts under their Chart of Accounts parent; top-level accounts are their own group', () => {
    expect(report.revenue.groups).toEqual([
      {
        id: 'G:Direct Revenue',
        name: 'G:Direct Revenue',
        total: '500.000',
        accounts: [
          { id: 'iGV Partner Fee', name: 'iGV Partner Fee', amount: '500.000' },
        ],
      },
      {
        id: 'Miscellaneous Revenue',
        name: 'Miscellaneous Revenue',
        total: '50.000',
        accounts: [
          {
            id: 'Miscellaneous Revenue',
            name: 'Miscellaneous Revenue',
            amount: '50.000',
          },
        ],
      },
    ]);
    expect(report.costs.OVERHEAD.groups[0]).toMatchObject({
      name: 'G:Overhead',
      total: '120.000',
    });
    expect(
      report.costs.OVERHEAD.groups[0].accounts.map((a) => a.amount),
    ).toEqual(['100.000', '20.000']);
  });

  it('shows contra-revenue separately and subtracts it from gross revenue', () => {
    expect(report.revenue.total).toBe('550.000');
    expect(report.contraRevenue).toMatchObject({ total: '30.000' });
    expect(report.contraRevenue.groups[0].name).toBe('G:Direct Revenue');
    expect(report.netRevenue).toBe('520.000');
  });

  it('totals each cost section, total expenses and the net result', () => {
    expect(report.costs.EXPENSE.total).toBe('5.000');
    expect(report.costs.LOSS).toMatchObject({
      label: 'Losses',
      total: '50.000',
    });
    expect(report.costs.DIRECT_COST.total).toBe('0.000');
    expect(report.totalExpenses).toBe('175.000');
    expect(report.net).toBe('345.000');
    expect(report.result).toBe('SURPLUS');
  });

  it('never shows treasury or control accounts', () => {
    expect(JSON.stringify(report)).not.toMatch(/Bank 1|Owed to members/);
  });

  it('hides zero accounts unless includeZero', () => {
    const empty = buildPnlReport(range, [], accounts);
    expect(empty.revenue.groups).toEqual([]);
    expect(empty.result).toBe('BREAK_EVEN');
    const all = buildPnlReport(range, [], accounts, { includeZero: true });
    expect(all.costs.OVERHEAD.groups[0].accounts).toHaveLength(2);
  });

  it('labels a deficit', () => {
    expect(
      buildPnlReport(range, [sum('Office', '10', '0')], accounts).result,
    ).toBe('DEFICIT');
  });
});
