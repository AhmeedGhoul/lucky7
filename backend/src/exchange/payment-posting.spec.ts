import { Prisma } from '@prisma/client';
import { normalizeAndValidateLines } from '../ledger/ledger.validation';
import { PostingAccounts } from '../transactions/posting';
import { paymentLines, paymentSourceOf } from './payment-posting';

const ACC: PostingAccounts = {
  BANK_1: 'bank1',
  BANK_2: 'bank2',
  PETTY_CASH: 'petty',
  MEMBER_HELD_FUNDS: 'held',
  OWED_TO_MEMBERS: 'owed',
  MEMBER_ADVANCES: 'adv',
};
const REVENUE = 'igta-partner-fee';
const amount = new Prisma.Decimal('250.000');

describe('exchange payment posting (gap analysis §3, income rows)', () => {
  it.each([
    ['BANK_1', null, 'BANK_1', 'bank1', null],
    ['BANK_2', null, 'BANK_2', 'bank2', null],
    ['CASH', null, 'PETTY_CASH', 'petty', null],
    ['CASH', 'member-1', 'MEMBER_HELD', 'held', 'member-1'],
  ] as const)(
    '%s (member %s) -> %s: Dr %s / Cr revenue, balanced',
    (method, member, source, debitAccount, personId) => {
      expect(paymentSourceOf(method, member)).toBe(source);
      const lines = paymentLines(
        { amount, method, collectedByMemberId: member },
        REVENUE,
        ACC,
      );
      expect(lines).toEqual([
        { accountId: debitAccount, personId, debit: '250.000' },
        { accountId: REVENUE, personId: null, credit: '250.000' },
      ]);
      // The ledger's own validation accepts it: balanced, one debit, one credit.
      expect(() => normalizeAndValidateLines(lines)).not.toThrow();
    },
  );

  it('a bank payment cannot name a cash holder', () => {
    expect(() => paymentSourceOf('BANK_1', 'member-1')).toThrow(/no member/);
    expect(() => paymentSourceOf('BANK_2', 'member-1')).toThrow(/no member/);
  });
});
