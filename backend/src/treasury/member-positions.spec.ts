import { NormalBalance, Prisma } from '@prisma/client';
import { toPositions } from './member-positions';

const d = (v: string) => new Prisma.Decimal(v);
const people = new Map([
  ['a', { id: 'a', fullName: 'Amira', type: 'LC_MEMBER' }],
  ['b', { id: 'b', fullName: 'Bilel', type: 'LC_MEMBER' }],
  ['c', { id: 'c', fullName: 'Chaima', type: 'LC_MEMBER' }],
]);

describe('toPositions', () => {
  it('nets credit-normal balances per person and drops zero rows', () => {
    const rows = toPositions(
      [
        { personId: 'a', debit: d('40'), credit: d('100') },
        { personId: 'b', debit: d('50'), credit: d('50') },
        { personId: 'c', debit: null, credit: d('250.5') },
        { personId: null, debit: null, credit: d('1') },
      ],
      NormalBalance.CREDIT,
      people,
    );
    expect(rows).toEqual([
      { person: people.get('c'), amount: '250.500' },
      { person: people.get('a'), amount: '60.000' },
    ]);
  });

  it('nets debit-normal balances (advances) and the rows sum to the account total', () => {
    const sums = [
      { personId: 'a', debit: d('300'), credit: d('120') },
      { personId: 'b', debit: d('80'), credit: null },
    ];
    const rows = toPositions(sums, NormalBalance.DEBIT, people);
    const total = rows.reduce((s, r) => s.plus(r.amount), d('0'));
    const accountTotal = sums.reduce(
      (s, r) => s.plus(r.debit ?? 0).minus(r.credit ?? 0),
      d('0'),
    );
    expect(total.toFixed(3)).toBe(accountTotal.toFixed(3));
    expect(rows.map((r) => r.amount)).toEqual(['180.000', '80.000']);
  });
});
