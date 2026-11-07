import {
  AccountClassification,
  ExchangePaymentMethod,
  PaymentSource,
  Prisma,
  TransactionType,
} from '@prisma/client';
import type { LineInput } from '../ledger/ledger.validation';
import { buildJournalLines, PostingAccounts } from '../transactions/posting';
import { sourceFromMethod } from '../transactions/transaction-rules';

/**
 * Where an exchange payment's money lands — the same income mapping as transactions (gap analysis §3):
 * Bank 1 / Bank 2 → that bank; Cash without a member → Petty Cash; Cash with a member →
 * Member-held funds [member] (handed over later with POST /treasury/handovers, no P&L effect).
 */
export function paymentSourceOf(
  method: ExchangePaymentMethod,
  collectedByMemberId: string | null,
): PaymentSource {
  // sourceFromMethod throws if a bank payment names a member.
  return sourceFromMethod(
    TransactionType.INCOME,
    method,
    collectedByMemberId,
  ) as PaymentSource;
}

/** The one balanced entry a payment posts: Dr location (or held [m]) / Cr the collection's revenue account (A2). */
export function paymentLines(
  payment: {
    amount: Prisma.Decimal;
    method: ExchangePaymentMethod;
    collectedByMemberId: string | null;
  },
  revenueAccountId: string,
  accounts: PostingAccounts,
): LineInput[] {
  return buildJournalLines(
    {
      type: TransactionType.INCOME,
      amount: payment.amount,
      accountId: revenueAccountId,
      classification: AccountClassification.REVENUE,
      paymentSource: paymentSourceOf(
        payment.method,
        payment.collectedByMemberId,
      ),
      memberId: payment.collectedByMemberId,
    },
    accounts,
  );
}
