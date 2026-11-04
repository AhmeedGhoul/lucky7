import {
  AccountClassification as C,
  PaymentSource as S,
  TransactionType as T,
} from '@prisma/client';

/**
 * The transaction book's business rules (spec §4.1–4.2), in one place.
 * Pure functions: no database, easy to unit-test.
 */

/** Which account classes a transaction type may use. */
export const ACCOUNT_CLASSES_BY_TYPE: Readonly<Record<T, readonly C[]>> = {
  // CONTRA_REVENUE on an Income = a refund (money leaves the LC). Decided with the user.
  [T.INCOME]: [C.REVENUE, C.CONTRA_REVENUE],
  [T.EXPENSE]: [
    C.DIRECT_COST,
    C.EXPENSE,
    C.OVERHEAD,
    C.AFFILIATION_FEE,
    C.LOSS,
  ],
};

/** Where the money can come from / go to, per transaction type. */
export const PAYMENT_SOURCES_BY_TYPE: Readonly<Record<T, readonly S[]>> = {
  [T.INCOME]: [S.BANK_1, S.BANK_2, S.PETTY_CASH, S.MEMBER_HELD],
  [T.EXPENSE]: [
    S.BANK_1,
    S.BANK_2,
    S.PETTY_CASH,
    S.PERSONAL_FUNDS,
    S.MEMBER_HELD,
    S.MEMBER_ADVANCE,
  ],
};

/** Payment sources that are an LC treasury location (Bank 1, Bank 2, Petty Cash). */
export const TREASURY_SOURCES: ReadonlySet<S> = new Set([
  S.BANK_1,
  S.BANK_2,
  S.PETTY_CASH,
]);

/** Sources where a named LC member holds/paid the money, so the member field is required. */
export function sourceNeedsMember(source: S | null | undefined): boolean {
  return source != null && !TREASURY_SOURCES.has(source);
}

export function isRefundAccount(classification: C): boolean {
  return classification === C.CONTRA_REVENUE;
}

export function accountMatchesType(type: T, classification: C): boolean {
  return ACCOUNT_CLASSES_BY_TYPE[type].includes(classification);
}

export function sourceAllowedForType(type: T, source: S): boolean {
  return PAYMENT_SOURCES_BY_TYPE[type].includes(source);
}

export interface RuleCheckInput {
  type: T;
  classification: C;
  paymentSource: S | null;
  counterpartyId: string | null;
  memberId: string | null;
  /** True when the transaction is (becoming) Done: everything must then be complete. */
  done: boolean;
}

/** Returns human-readable problems; an empty list means the transaction is valid. */
export function checkTransactionRules(input: RuleCheckInput): string[] {
  const problems: string[] = [];
  const typeLabel = input.type === T.INCOME ? 'Income' : 'Expense';

  if (!accountMatchesType(input.type, input.classification)) {
    problems.push(
      `${typeLabel} must use a ${ACCOUNT_CLASSES_BY_TYPE[input.type].join(' / ')} account (got ${input.classification})`,
    );
  }
  if (
    input.paymentSource &&
    !sourceAllowedForType(input.type, input.paymentSource)
  ) {
    problems.push(
      `Payment source ${input.paymentSource} is not allowed for ${typeLabel} (allowed: ${PAYMENT_SOURCES_BY_TYPE[input.type].join(', ')})`,
    );
  }

  const memberField =
    input.type === T.INCOME ? 'receivedByMemberId' : 'paidByMemberId';
  if (input.memberId && !sourceNeedsMember(input.paymentSource)) {
    problems.push(
      `${memberField} is only used with a member payment source (not ${input.paymentSource ?? 'none'})`,
    );
  }

  if (input.done) {
    if (!input.paymentSource)
      problems.push('A Done transaction needs a payment source');
    if (!input.counterpartyId) {
      problems.push(
        input.type === T.INCOME
          ? 'A Done income needs a payer'
          : 'A Done expense needs a payee',
      );
    }
    if (sourceNeedsMember(input.paymentSource) && !input.memberId) {
      problems.push(
        `Payment source ${input.paymentSource} requires ${memberField}`,
      );
    }
  }
  return problems;
}
