import {
  AccountClassification as C,
  PaymentSource as S,
  TransactionType as T,
} from '@prisma/client';
import { checkTransactionRules, RuleCheckInput } from './transaction-rules';

const base: RuleCheckInput = {
  type: T.INCOME,
  classification: C.REVENUE,
  paymentSource: S.BANK_1,
  counterpartyId: 'payer',
  memberId: null,
  done: true,
};
const check = (overrides: Partial<RuleCheckInput>) =>
  checkTransactionRules({ ...base, ...overrides });

describe('checkTransactionRules', () => {
  it('accepts a complete Done income to Bank 1', () => {
    expect(check({})).toEqual([]);
  });

  describe('account must match the type', () => {
    it.each([C.REVENUE, C.CONTRA_REVENUE])(
      'income may use %s',
      (classification) => {
        expect(check({ classification })).toEqual([]);
      },
    );
    it.each([
      C.DIRECT_COST,
      C.EXPENSE,
      C.OVERHEAD,
      C.AFFILIATION_FEE,
      C.LOSS,
      C.ASSET_CASH,
      C.CONTROL,
    ])('income may not use %s', (classification) => {
      expect(check({ classification })[0]).toMatch(/Income must use/);
    });
    it.each([C.DIRECT_COST, C.EXPENSE, C.OVERHEAD, C.AFFILIATION_FEE, C.LOSS])(
      'expense may use %s',
      (classification) => {
        expect(check({ type: T.EXPENSE, classification })).toEqual([]);
      },
    );
    it.each([C.REVENUE, C.CONTRA_REVENUE, C.ASSET_CASH, C.CONTROL])(
      'expense may not use %s',
      (classification) => {
        expect(check({ type: T.EXPENSE, classification })[0]).toMatch(
          /Expense must use/,
        );
      },
    );
  });

  describe('payment source depends on the type', () => {
    it.each([S.PERSONAL_FUNDS, S.MEMBER_ADVANCE])(
      'income cannot come from %s',
      (paymentSource) => {
        expect(check({ paymentSource, memberId: 'm' }).join()).toMatch(
          /not allowed for Income/,
        );
      },
    );
    it.each([S.BANK_1, S.BANK_2, S.PETTY_CASH])(
      'expense can be paid from %s',
      (paymentSource) => {
        expect(
          check({ type: T.EXPENSE, classification: C.OVERHEAD, paymentSource }),
        ).toEqual([]);
      },
    );
    it.each([S.PERSONAL_FUNDS, S.MEMBER_HELD, S.MEMBER_ADVANCE])(
      'expense from %s needs the member who paid',
      (paymentSource) => {
        const expense = {
          type: T.EXPENSE,
          classification: C.OVERHEAD,
          paymentSource,
        };
        expect(check({ ...expense, memberId: 'm' })).toEqual([]);
        expect(check({ ...expense, memberId: null }).join()).toMatch(
          /requires paidByMemberId/,
        );
      },
    );
  });

  it('income collected by a member needs receivedByMemberId', () => {
    expect(check({ paymentSource: S.MEMBER_HELD, memberId: 'm' })).toEqual([]);
    expect(check({ paymentSource: S.MEMBER_HELD }).join()).toMatch(
      /requires receivedByMemberId/,
    );
  });

  it('a member is not allowed with a treasury source', () => {
    expect(check({ memberId: 'm' }).join()).toMatch(
      /only used with a member payment source/,
    );
  });

  it('a Done transaction must be complete', () => {
    expect(check({ paymentSource: null }).join()).toMatch(
      /needs a payment source/,
    );
    expect(check({ counterpartyId: null }).join()).toMatch(/needs a payer/);
    expect(
      check({
        type: T.EXPENSE,
        classification: C.OVERHEAD,
        counterpartyId: null,
      }).join(),
    ).toMatch(/needs a payee/);
  });

  it('a Draft may be incomplete', () => {
    expect(
      check({ done: false, paymentSource: null, counterpartyId: null }),
    ).toEqual([]);
    expect(
      check({ done: false, paymentSource: S.MEMBER_HELD, memberId: null }),
    ).toEqual([]);
  });
});
