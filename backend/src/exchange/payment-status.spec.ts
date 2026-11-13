import { Prisma } from '@prisma/client';
import { collectionAmounts } from './payment-status';

const d = (v: string) => new Prisma.Decimal(v);
const pay = (amount: string, reversed = false) => ({
  amount: d(amount),
  reversedAt: reversed ? new Date() : null,
});

describe('collectionAmounts (computed, never stored)', () => {
  it('UNPAID, PARTIAL, PAID', () => {
    expect(collectionAmounts(d('250'), [])).toEqual({
      expected: '250.000',
      paid: '0.000',
      outstanding: '250.000',
      status: 'UNPAID',
    });
    expect(collectionAmounts(d('250'), [pay('100.500')])).toMatchObject({
      paid: '100.500',
      outstanding: '149.500',
      status: 'PARTIAL',
    });
    expect(
      collectionAmounts(d('250'), [pay('100.500'), pay('149.500')]),
    ).toMatchObject({ paid: '250.000', outstanding: '0.000', status: 'PAID' });
  });

  it('ignores reversed payments', () => {
    expect(
      collectionAmounts(d('250'), [pay('250', true), pay('50')]),
    ).toMatchObject({ paid: '50.000', status: 'PARTIAL' });
  });

  it('no amount due yet -> TO_BE_SET', () => {
    expect(collectionAmounts(null, [])).toEqual({
      expected: null,
      paid: '0.000',
      outstanding: null,
      status: 'TO_BE_SET',
    });
  });

  it('V22: a re-approved participant owes nothing, whatever the stored amount', () => {
    expect(collectionAmounts(d('0'), [], true)).toEqual({
      expected: '0.000',
      paid: '0.000',
      outstanding: '0.000',
      status: 'REAPPROVED',
    });
  });
});
