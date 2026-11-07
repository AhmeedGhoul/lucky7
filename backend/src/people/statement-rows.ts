import {
  MovementNature,
  MovementType as M,
  NormalBalance,
  PaymentSource as S,
  Prisma,
  TransactionType as T,
} from '@prisma/client';

/** The person-tracked balances a statement shows, by account systemKey. */
export const PERSON_BALANCE_KEYS = {
  MEMBER_HELD_FUNDS: 'memberHeldFunds',
  MEMBER_ADVANCES: 'advancesOutstanding',
  OWED_TO_MEMBERS: 'owedForPersonalExpenses',
  LOANS_PAYABLE: 'loanOwedByLc',
} as const;
export type PersonBalanceKey = keyof typeof PERSON_BALANCE_KEYS;
export type PersonBalanceName = (typeof PERSON_BALANCE_KEYS)[PersonBalanceKey];

/** What a history row was, from the person's point of view. */
export type HistoryKind =
  | 'PAID_TO_LC' // they paid the LC (as payer)
  | 'REFUNDED_BY_LC' // the LC refunded them
  | 'PAID_BY_LC' // the LC paid them for goods/services (as payee)
  | 'COLLECTED_FOR_LC' // they received LC income on its behalf
  | 'PAID_PERSONALLY' // they paid an LC expense from their own pocket
  | 'SPENT_FROM_HELD_FUNDS' // they paid an LC expense from money they held for the LC
  | 'SPENT_FROM_ADVANCE' // they paid an LC expense from an advance
  | 'HANDED_OVER' // they handed collected money to treasury
  | 'REIMBURSED' // the LC reimbursed them
  | 'ADVANCE_RECEIVED' // the LC advanced them money
  | 'ADVANCE_RETURNED' // they returned unused advance money
  | 'LOAN_GIVEN' // they lent the LC money
  | 'LOAN_REPAID' // the LC repaid their loan
  | 'OTHER';

export type HistoryRole = 'PAYER' | 'PAYEE' | 'MEMBER' | 'LENDER' | 'OTHER';

export type HistorySource =
  | {
      kind: 'transaction';
      type: T;
      paymentSource: S | null;
      isRefund: boolean;
      /** The person is the payer/payee. */
      isCounterparty: boolean;
      /** The person is the member who collected/paid. */
      isMember: boolean;
    }
  | { kind: 'movement'; type: M; nature: MovementNature | null }
  /** An exchange participant's payment: the participant paid, or a member collected the cash. */
  | { kind: 'exchange_payment'; isMember: boolean }
  | { kind: 'other' };

/** Pure: names a history row (what happened, and the person's role in it). */
export function classifyHistoryRow(src: HistorySource): {
  kind: HistoryKind;
  role: HistoryRole;
} {
  if (src.kind === 'transaction') {
    // If the same person is both member and counterparty, the member role matters more.
    if (src.isMember) {
      if (src.type === T.INCOME)
        return { kind: 'COLLECTED_FOR_LC', role: 'MEMBER' };
      switch (src.paymentSource) {
        case S.PERSONAL_FUNDS:
          return { kind: 'PAID_PERSONALLY', role: 'MEMBER' };
        case S.MEMBER_HELD:
          return { kind: 'SPENT_FROM_HELD_FUNDS', role: 'MEMBER' };
        case S.MEMBER_ADVANCE:
          return { kind: 'SPENT_FROM_ADVANCE', role: 'MEMBER' };
        default:
          return { kind: 'OTHER', role: 'MEMBER' };
      }
    }
    if (src.isCounterparty) {
      if (src.type === T.EXPENSE) return { kind: 'PAID_BY_LC', role: 'PAYEE' };
      return src.isRefund
        ? { kind: 'REFUNDED_BY_LC', role: 'PAYEE' }
        : { kind: 'PAID_TO_LC', role: 'PAYER' };
    }
    return { kind: 'OTHER', role: 'OTHER' };
  }

  if (src.kind === 'exchange_payment')
    return src.isMember
      ? { kind: 'COLLECTED_FOR_LC', role: 'MEMBER' }
      : { kind: 'PAID_TO_LC', role: 'PAYER' };

  if (src.kind === 'movement') {
    switch (src.type) {
      case M.MEMBER_HANDOVER:
        return { kind: 'HANDED_OVER', role: 'MEMBER' };
      case M.MEMBER_REIMBURSEMENT:
        return { kind: 'REIMBURSED', role: 'MEMBER' };
      case M.ADVANCE_TO_MEMBER:
        return { kind: 'ADVANCE_RECEIVED', role: 'MEMBER' };
      case M.ADVANCE_RETURN:
        return { kind: 'ADVANCE_RETURNED', role: 'MEMBER' };
      case M.DEPOSIT:
        return src.nature === MovementNature.LOAN
          ? { kind: 'LOAN_GIVEN', role: 'LENDER' }
          : { kind: 'OTHER', role: 'OTHER' };
      case M.WITHDRAWAL:
        return src.nature === MovementNature.LOAN
          ? { kind: 'LOAN_REPAID', role: 'LENDER' }
          : { kind: 'OTHER', role: 'OTHER' };
      default:
        return { kind: 'OTHER', role: 'OTHER' };
    }
  }
  return { kind: 'OTHER', role: 'OTHER' };
}

export interface EffectLine {
  personId: string | null;
  debit: Prisma.Decimal;
  credit: Prisma.Decimal;
  account: { systemKey: string | null; normalBalance: NormalBalance };
}

/**
 * Pure: how one journal entry changed this person's balances, shown in the natural direction
 * (+ means the person holds more / is owed more). Only lines tagged with the person count.
 */
export function balanceEffects(
  lines: EffectLine[],
  personId: string,
): Record<PersonBalanceName, string> {
  const zero = new Prisma.Decimal(0);
  const out = Object.fromEntries(
    Object.values(PERSON_BALANCE_KEYS).map((name) => [name, zero]),
  ) as Record<PersonBalanceName, Prisma.Decimal>;

  for (const l of lines) {
    const key = l.account.systemKey as PersonBalanceKey | null;
    if (l.personId !== personId || !key || !(key in PERSON_BALANCE_KEYS))
      continue;
    const change =
      l.account.normalBalance === NormalBalance.DEBIT
        ? l.debit.minus(l.credit)
        : l.credit.minus(l.debit);
    const name = PERSON_BALANCE_KEYS[key];
    out[name] = out[name].plus(change);
  }
  return Object.fromEntries(
    Object.entries(out).map(([k, v]) => [k, v.toFixed(3)]),
  ) as Record<PersonBalanceName, string>;
}

export type Settlement = 'SETTLED' | 'UNSETTLED' | 'PARTIAL';

/**
 * Pure (assumption A7): whether a history row is still open.
 * - A personal expense uses its own reimbursement status.
 * - Rows that feed held funds, an advance or a loan stay UNSETTLED while that balance is non-zero.
 * - Plain payer/payee rows are settled when they post.
 */
export function historySettlement(
  kind: HistoryKind,
  ctx: {
    personalExpenseStatus?: Settlement;
    balances: Record<PersonBalanceName, Prisma.Decimal>;
  },
): Settlement {
  const open = (b: PersonBalanceName): Settlement =>
    ctx.balances[b].isZero() ? 'SETTLED' : 'UNSETTLED';
  switch (kind) {
    case 'PAID_PERSONALLY':
      return ctx.personalExpenseStatus ?? 'SETTLED';
    case 'REIMBURSED':
      return open('owedForPersonalExpenses');
    case 'COLLECTED_FOR_LC':
    case 'SPENT_FROM_HELD_FUNDS':
    case 'HANDED_OVER':
      return open('memberHeldFunds');
    case 'ADVANCE_RECEIVED':
    case 'ADVANCE_RETURNED':
    case 'SPENT_FROM_ADVANCE':
      return open('advancesOutstanding');
    case 'LOAN_GIVEN':
    case 'LOAN_REPAID':
      return open('loanOwedByLc');
    default:
      return 'SETTLED';
  }
}
