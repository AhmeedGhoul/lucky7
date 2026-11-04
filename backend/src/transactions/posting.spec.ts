import {
  AccountClassification as C,
  PaymentSource as S,
  Prisma,
  TransactionType as T,
} from '@prisma/client';
import { buildJournalLines, PostingAccounts } from './posting';

const accounts: PostingAccounts = {
  BANK_1: 'bank1',
  BANK_2: 'bank2',
  PETTY_CASH: 'petty',
  MEMBER_HELD_FUNDS: 'held',
  OWED_TO_MEMBERS: 'owed',
  MEMBER_ADVANCES: 'advances',
};

const post = (
  type: T,
  classification: C,
  paymentSource: S,
  memberId: string | null = null,
) =>
  buildJournalLines(
    {
      type,
      classification,
      paymentSource,
      memberId,
      accountId: 'pnl',
      amount: new Prisma.Decimal('100.5'),
    },
    accounts,
  );

describe('buildJournalLines', () => {
  it.each([
    [S.BANK_1, 'bank1'],
    [S.BANK_2, 'bank2'],
    [S.PETTY_CASH, 'petty'],
  ])('income to %s: debit the location, credit revenue', (source, location) => {
    expect(post(T.INCOME, C.REVENUE, source)).toEqual([
      { accountId: location, personId: null, debit: '100.500' },
      { accountId: 'pnl', personId: null, credit: '100.500' },
    ]);
  });

  it('income collected by a member: debit Member-held funds for that member', () => {
    expect(post(T.INCOME, C.REVENUE, S.MEMBER_HELD, 'ali')).toEqual([
      { accountId: 'held', personId: 'ali', debit: '100.500' },
      { accountId: 'pnl', personId: null, credit: '100.500' },
    ]);
  });

  it('refund (contra-revenue) from Bank 1: debit the contra account, money leaves Bank 1', () => {
    expect(post(T.INCOME, C.CONTRA_REVENUE, S.BANK_1)).toEqual([
      { accountId: 'pnl', personId: null, debit: '100.500' },
      { accountId: 'bank1', personId: null, credit: '100.500' },
    ]);
  });

  it('refund paid by a member out of collected money: credit Member-held funds', () => {
    expect(post(T.INCOME, C.CONTRA_REVENUE, S.MEMBER_HELD, 'ali')).toEqual([
      { accountId: 'pnl', personId: null, debit: '100.500' },
      { accountId: 'held', personId: 'ali', credit: '100.500' },
    ]);
  });

  it.each([
    [S.BANK_1, 'bank1'],
    [S.BANK_2, 'bank2'],
    [S.PETTY_CASH, 'petty'],
  ])(
    'expense from %s: debit expense, credit the location',
    (source, location) => {
      expect(post(T.EXPENSE, C.OVERHEAD, source)).toEqual([
        { accountId: 'pnl', personId: null, debit: '100.500' },
        { accountId: location, personId: null, credit: '100.500' },
      ]);
    },
  );

  it.each([
    [S.PERSONAL_FUNDS, 'owed'],
    [S.MEMBER_HELD, 'held'],
    [S.MEMBER_ADVANCE, 'advances'],
  ])(
    'expense from %s: credit the matching control account for the member',
    (source, control) => {
      expect(post(T.EXPENSE, C.DIRECT_COST, source, 'sara')).toEqual([
        { accountId: 'pnl', personId: null, debit: '100.500' },
        { accountId: control, personId: 'sara', credit: '100.500' },
      ]);
    },
  );

  it('every entry is balanced', () => {
    for (const lines of [
      post(T.INCOME, C.REVENUE, S.BANK_1),
      post(T.EXPENSE, C.LOSS, S.PERSONAL_FUNDS, 'sara'),
    ]) {
      const debit = lines.reduce(
        (s, l) => s.plus(l.debit ?? 0),
        new Prisma.Decimal(0),
      );
      const credit = lines.reduce(
        (s, l) => s.plus(l.credit ?? 0),
        new Prisma.Decimal(0),
      );
      expect(debit.equals(credit)).toBe(true);
    }
  });

  it('refuses a member source without a member (a bug guard)', () => {
    expect(() => post(T.EXPENSE, C.OVERHEAD, S.PERSONAL_FUNDS, null)).toThrow(
      /requires a member/,
    );
  });
});
