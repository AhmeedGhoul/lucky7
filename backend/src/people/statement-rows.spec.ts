import {
  MovementNature as N,
  MovementType as M,
  NormalBalance,
  PaymentSource as S,
  Prisma,
  TransactionType as T,
} from '@prisma/client';
import {
  balanceEffects,
  classifyHistoryRow,
  HistorySource,
} from './statement-rows';

const tx = (
  over: Partial<Extract<HistorySource, { kind: 'transaction' }>>,
): HistorySource => ({
  kind: 'transaction',
  type: T.INCOME,
  paymentSource: S.BANK_1,
  isRefund: false,
  isCounterparty: false,
  isMember: false,
  ...over,
});

describe('classifyHistoryRow', () => {
  it.each([
    [tx({ isCounterparty: true }), 'PAID_TO_LC', 'PAYER'],
    [tx({ isCounterparty: true, isRefund: true }), 'REFUNDED_BY_LC', 'PAYEE'],
    [tx({ type: T.EXPENSE, isCounterparty: true }), 'PAID_BY_LC', 'PAYEE'],
    [
      tx({ paymentSource: S.MEMBER_HELD, isMember: true }),
      'COLLECTED_FOR_LC',
      'MEMBER',
    ],
    [
      tx({ type: T.EXPENSE, paymentSource: S.PERSONAL_FUNDS, isMember: true }),
      'PAID_PERSONALLY',
      'MEMBER',
    ],
    [
      tx({ type: T.EXPENSE, paymentSource: S.MEMBER_HELD, isMember: true }),
      'SPENT_FROM_HELD_FUNDS',
      'MEMBER',
    ],
    [
      tx({ type: T.EXPENSE, paymentSource: S.MEMBER_ADVANCE, isMember: true }),
      'SPENT_FROM_ADVANCE',
      'MEMBER',
    ],
  ])('transaction %#', (src, kind, role) => {
    expect(classifyHistoryRow(src)).toEqual({ kind, role });
  });

  it('member role wins when the person is both member and counterparty', () => {
    expect(
      classifyHistoryRow(
        tx({
          type: T.EXPENSE,
          paymentSource: S.PERSONAL_FUNDS,
          isMember: true,
          isCounterparty: true,
        }),
      ),
    ).toEqual({ kind: 'PAID_PERSONALLY', role: 'MEMBER' });
  });

  it.each([
    [M.MEMBER_HANDOVER, null, 'HANDED_OVER', 'MEMBER'],
    [M.MEMBER_REIMBURSEMENT, null, 'REIMBURSED', 'MEMBER'],
    [M.ADVANCE_TO_MEMBER, null, 'ADVANCE_RECEIVED', 'MEMBER'],
    [M.ADVANCE_RETURN, null, 'ADVANCE_RETURNED', 'MEMBER'],
    [M.DEPOSIT, N.LOAN, 'LOAN_GIVEN', 'LENDER'],
    [M.WITHDRAWAL, N.LOAN, 'LOAN_REPAID', 'LENDER'],
    [M.TRANSFER, null, 'OTHER', 'OTHER'],
  ])('movement %s', (type, nature, kind, role) => {
    expect(classifyHistoryRow({ kind: 'movement', type, nature })).toEqual({
      kind,
      role,
    });
  });
});

describe('balanceEffects', () => {
  const d = (n: number) => new Prisma.Decimal(n);
  const held = {
    systemKey: 'MEMBER_HELD_FUNDS',
    normalBalance: NormalBalance.DEBIT,
  };
  const owed = {
    systemKey: 'OWED_TO_MEMBERS',
    normalBalance: NormalBalance.CREDIT,
  };
  const bank = { systemKey: 'BANK_1', normalBalance: NormalBalance.DEBIT };

  it('collection: member-held +150 for that member only', () => {
    expect(
      balanceEffects(
        [
          { personId: 'ali', debit: d(150), credit: d(0), account: held },
          { personId: null, debit: d(0), credit: d(150), account: bank },
        ],
        'ali',
      ),
    ).toEqual({
      memberHeldFunds: '150.000',
      advancesOutstanding: '0.000',
      owedForPersonalExpenses: '0.000',
      loanOwedByLc: '0.000',
    });
  });

  it('reimbursement: owed by the LC goes down (credit-normal account debited)', () => {
    expect(
      balanceEffects(
        [{ personId: 'sara', debit: d(100), credit: d(0), account: owed }],
        'sara',
      ),
    ).toMatchObject({
      owedForPersonalExpenses: '-100.000',
    });
  });

  it("ignores other people's lines and non-person accounts", () => {
    expect(
      balanceEffects(
        [
          { personId: 'other', debit: d(5), credit: d(0), account: held },
          { personId: 'sara', debit: d(5), credit: d(0), account: bank },
        ],
        'sara',
      ).memberHeldFunds,
    ).toBe('0.000');
  });
});
