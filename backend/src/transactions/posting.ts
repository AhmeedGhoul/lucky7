import {
  AccountClassification,
  PaymentSource as S,
  Prisma,
  TransactionType as T,
} from '@prisma/client';
import type { LineInput } from '../ledger/ledger.validation';
import { isRefundAccount } from './transaction-rules';

/** System accounts the posting rules need, by systemKey -> account id. */
export type PostingAccountKey =
  | 'BANK_1'
  | 'BANK_2'
  | 'PETTY_CASH'
  | 'MEMBER_HELD_FUNDS'
  | 'OWED_TO_MEMBERS'
  | 'MEMBER_ADVANCES';
export type PostingAccounts = Readonly<Record<PostingAccountKey, string>>;
export const POSTING_ACCOUNT_KEYS: readonly PostingAccountKey[] = [
  'BANK_1',
  'BANK_2',
  'PETTY_CASH',
  'MEMBER_HELD_FUNDS',
  'OWED_TO_MEMBERS',
  'MEMBER_ADVANCES',
];

export interface PostableTransaction {
  type: T;
  amount: Prisma.Decimal;
  accountId: string;
  classification: AccountClassification;
  paymentSource: S;
  memberId: string | null;
}

/**
 * Where the money is (for income) or came from (for expenses): the "other side" of the entry.
 * Treasury sources map to Bank 1 / Bank 2 / Petty Cash; member sources to a control account
 * line tagged with the member.
 */
function moneySide(
  source: S,
  memberId: string | null,
  accounts: PostingAccounts,
): { accountId: string; personId: string | null } {
  switch (source) {
    case S.BANK_1:
      return { accountId: accounts.BANK_1, personId: null };
    case S.BANK_2:
      return { accountId: accounts.BANK_2, personId: null };
    case S.PETTY_CASH:
      return { accountId: accounts.PETTY_CASH, personId: null };
    case S.MEMBER_HELD:
      return {
        accountId: accounts.MEMBER_HELD_FUNDS,
        personId: required(memberId),
      };
    case S.PERSONAL_FUNDS:
      return {
        accountId: accounts.OWED_TO_MEMBERS,
        personId: required(memberId),
      };
    case S.MEMBER_ADVANCE:
      return {
        accountId: accounts.MEMBER_ADVANCES,
        personId: required(memberId),
      };
  }
}

/**
 * The journal lines a Done transaction posts:
 *
 * | Case                                 | Debit                    | Credit                   |
 * |--------------------------------------|--------------------------|--------------------------|
 * | Income -> Bank/Petty Cash            | location                 | revenue                  |
 * | Income -> collected by a member      | Member-held funds [m]    | revenue                  |
 * | Refund (contra) from Bank/Petty/held | contra account           | location / held [m]      |
 * | Expense from Bank/Petty Cash         | expense                  | location                 |
 * | Expense from Personal Funds          | expense                  | Owed to members [m]      |
 * | Expense from member-held funds       | expense                  | Member-held funds [m]    |
 * | Expense from an advance              | expense                  | Member advances [m]      |
 *
 * Money comes IN only for income on a revenue account. Refunds and expenses take money OUT.
 */
export function buildJournalLines(
  tx: PostableTransaction,
  accounts: PostingAccounts,
): LineInput[] {
  const amount = tx.amount.toFixed(3);
  const money = moneySide(tx.paymentSource, tx.memberId, accounts);
  const pnlLine = { accountId: tx.accountId, personId: null };

  const moneyComesIn =
    tx.type === T.INCOME && !isRefundAccount(tx.classification);
  return moneyComesIn
    ? [
        { ...money, debit: amount },
        { ...pnlLine, credit: amount },
      ]
    : [
        { ...pnlLine, debit: amount },
        { ...money, credit: amount },
      ];
}

function required(memberId: string | null): string {
  if (!memberId) throw new Error('This payment source requires a member');
  return memberId;
}

/** Loads the system accounts the posting rules need (id by systemKey). */
export async function loadPostingAccounts(
  tx: Prisma.TransactionClient,
): Promise<PostingAccounts> {
  const rows = await tx.chartOfAccount.findMany({
    where: { systemKey: { in: [...POSTING_ACCOUNT_KEYS] } },
    select: { id: true, systemKey: true },
  });
  const map = new Map<string, string>();
  for (const r of rows) if (r.systemKey) map.set(r.systemKey, r.id);

  const result = {} as Record<PostingAccountKey, string>;
  for (const key of POSTING_ACCOUNT_KEYS) {
    const id = map.get(key);
    if (!id) throw new Error(`System account ${key} is missing: run the seed`);
    result[key] = id;
  }
  return result;
}
