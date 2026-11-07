import { Prisma, TransactionType } from '@prisma/client';
import { formatDateOnly } from '../common/dates';
import {
  isRefundAccount,
  methodFromSource,
  PaymentMethod,
} from './transaction-rules';

/** The relations every transaction response needs. */
export const transactionInclude = {
  account: { select: { id: true, name: true, classification: true } },
  counterparty: { select: { id: true, fullName: true, type: true } },
  member: { select: { id: true, fullName: true, type: true } },
  responsibleUser: { select: { id: true, fullName: true, role: true } },
  _count: { select: { attachments: true } },
} satisfies Prisma.FinancialEventInclude;

export type TransactionRow = Prisma.FinancialEventGetPayload<{
  include: typeof transactionInclude;
}>;

type PersonRef = TransactionRow['counterparty'];

interface BaseView {
  id: string;
  type: TransactionType;
  /** True for an Income on a contra-revenue account: money going OUT (UI: "Refund / Discount"). */
  isRefund: boolean;
  amount: string;
  date: string;
  account: TransactionRow['account'];
  description: string | null;
  paymentSource: TransactionRow['paymentSource'];
  /** Bank 1 / Bank 2 / Cash, derived from paymentSource (VP decision V1). */
  paymentMethod: PaymentMethod | null;
  status: TransactionRow['status'];
  responsibleUser: TransactionRow['responsibleUser'];
  hasProof: boolean;
  createdAt: Date;
  updatedAt: Date;
}

/** Income: who paid the LC (or, for a refund, who was refunded) and the member who collected it. */
export interface IncomeView extends BaseView {
  type: 'INCOME';
  payer: PersonRef;
  receivedBy: PersonRef;
}

/** Expense: who received the money (supplier) and the member who paid, if any. */
export interface ExpenseView extends BaseView {
  type: 'EXPENSE';
  payee: PersonRef;
  paidBy: PersonRef;
}

export type TransactionView = IncomeView | ExpenseView;

/** DB row -> API shape. Only the people fields that belong to the transaction's type are present. */
export function toTransactionView(row: TransactionRow): TransactionView {
  const base = {
    id: row.id,
    isRefund: isRefundAccount(row.account.classification),
    amount: row.amount.toFixed(3),
    date: formatDateOnly(row.date),
    account: row.account,
    description: row.description,
    paymentSource: row.paymentSource,
    paymentMethod: methodFromSource(row.paymentSource),
    status: row.status,
    responsibleUser: row.responsibleUser,
    hasProof: row._count.attachments > 0,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  };
  return row.type === TransactionType.INCOME
    ? {
        ...base,
        type: 'INCOME',
        payer: row.counterparty,
        receivedBy: row.member,
      }
    : { ...base, type: 'EXPENSE', payee: row.counterparty, paidBy: row.member };
}
