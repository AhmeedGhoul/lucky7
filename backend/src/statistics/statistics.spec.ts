import { Prisma } from '@prisma/client';
import type { PnlReport } from '../reports/pnl-report';
import {
  averages,
  bestAndWorst,
  exchangeByCategory,
  percent,
  topAccounts,
} from './statistics';

const D = (v: string) => new Prisma.Decimal(v);
const section = (accounts: [string, string][]) => ({
  total: '0',
  groups: [
    {
      id: 'g',
      name: 'g',
      total: '0',
      accounts: accounts.map(([name, amount]) => ({ id: name, name, amount })),
    },
  ],
});

describe('statistics', () => {
  it('top accounts: biggest first, with their share; zero amounts left out', () => {
    const report = {
      revenue: section([
        ['A', '100.000'],
        ['B', '300.000'],
        ['C', '0.000'],
      ]),
      costs: {
        EXPENSE: section([['Rent', '50.000']]),
        OVERHEAD: section([['Office', '150.000']]),
      },
    } as unknown as PnlReport;
    expect(topAccounts(report, 'income')).toEqual([
      { name: 'B', amount: '300.000', share: '75.0' },
      { name: 'A', amount: '100.000', share: '25.0' },
    ]);
    expect(topAccounts(report, 'costs').map((a) => a.name)).toEqual([
      'Office',
      'Rent',
    ]);
  });

  it('percent never divides by zero', () => {
    expect(percent(D('1'), D('0'))).toBe('0.0');
    expect(percent(D('1'), D('3'))).toBe('33.3');
  });

  it('exchange by product: due, collected, rate (null when nothing is due yet)', () => {
    expect(
      exchangeByCategory([
        { category: 'IGTA', expected: D('250'), paid: D('250') },
        { category: 'IGTA', expected: D('280'), paid: D('0') },
        { category: 'IGV', expected: null, paid: D('0') },
        { category: null, expected: null, paid: D('0') },
      ]),
    ).toEqual([
      {
        category: 'IGV',
        participants: 1,
        expected: '0.000',
        collected: '0.000',
        outstanding: '0.000',
        collectionRate: null,
      },
      {
        category: 'IGTA',
        participants: 2,
        expected: '530.000',
        collected: '250.000',
        outstanding: '280.000',
        collectionRate: '47.2',
      },
    ]);
  });

  it('best and worst month ignore empty months; averages per month', () => {
    const months = [
      { month: '2026-09', income: '0', expenses: '0', net: '0' },
      { month: '2026-10', income: '500', expenses: '100', net: '400' },
      { month: '2026-11', income: '100', expenses: '300', net: '-200' },
    ];
    expect(bestAndWorst(months)).toEqual({ best: '2026-10', worst: '2026-11' });
    expect(bestAndWorst([months[0]])).toEqual({ best: null, worst: null });
    expect(averages(months)).toEqual({
      income: '200.000',
      expenses: '133.333',
      net: '66.667',
    });
  });
});
