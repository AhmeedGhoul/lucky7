import { NormalBalance, Prisma } from '@prisma/client';
import { toListBalances } from './list-balances';

const D = (v: string) => new Prisma.Decimal(v);

describe('toListBalances', () => {
  it('gives zeros to people with no lines', () => {
    const m = toListBalances(['a'], []);
    expect(m.get('a')).toEqual({
      memberHeldFunds: '0.000',
      advancesOutstanding: '0.000',
      owedByLc: '0.000',
    });
  });

  it('keeps held, advance and owed-by-LC separate (never netted)', () => {
    const m = toListBalances(
      ['a', 'b'],
      [
        {
          personId: 'a',
          systemKey: 'MEMBER_HELD_FUNDS',
          normalBalance: NormalBalance.DEBIT,
          debit: D('150'),
          credit: D('50'),
        },
        {
          personId: 'a',
          systemKey: 'OWED_TO_MEMBERS',
          normalBalance: NormalBalance.CREDIT,
          debit: D('10'),
          credit: D('80.5'),
        },
        {
          personId: 'a',
          systemKey: 'LOANS_PAYABLE',
          normalBalance: NormalBalance.CREDIT,
          debit: null,
          credit: D('100'),
        },
        {
          personId: 'b',
          systemKey: 'MEMBER_ADVANCES',
          normalBalance: NormalBalance.DEBIT,
          debit: D('200'),
          credit: D('200'),
        },
        {
          personId: 'z',
          systemKey: 'MEMBER_HELD_FUNDS',
          normalBalance: NormalBalance.DEBIT,
          debit: D('9'),
          credit: null,
        },
        {
          personId: 'a',
          systemKey: 'BANK_1',
          normalBalance: NormalBalance.DEBIT,
          debit: D('9'),
          credit: null,
        },
      ],
    );
    expect(m.get('a')).toEqual({
      memberHeldFunds: '100.000',
      advancesOutstanding: '0.000',
      owedByLc: '170.500',
    });
    expect(m.get('b')?.advancesOutstanding).toBe('0.000');
    expect(m.has('z')).toBe(false);
  });
});
