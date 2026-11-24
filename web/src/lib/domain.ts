// Shared shapes and labels, as the API sends them (the same backend as the app).

export type Location = 'BANK_1' | 'BANK_2' | 'PETTY_CASH';
export const LOCATIONS: Location[] = ['BANK_1', 'BANK_2', 'PETTY_CASH'];
export const BANKS: Location[] = ['BANK_1', 'BANK_2'];

/** V38: Bank 1 is UIB, Bank 2 is Attijari. */
export const LOCATION_LABEL: Record<Location, string> = {
  BANK_1: 'UIB',
  BANK_2: 'Attijari',
  PETTY_CASH: 'Petty Cash',
};

export type PaymentMethod = 'BANK_1' | 'BANK_2' | 'CASH';
export const METHOD_LABEL: Record<PaymentMethod, string> = {
  BANK_1: 'UIB',
  BANK_2: 'Attijari',
  CASH: 'Cash',
};

export type PaymentSource = 'BANK_1' | 'BANK_2' | 'PETTY_CASH' | 'PERSONAL_FUNDS' | 'MEMBER_HELD' | 'MEMBER_ADVANCE';
export const SOURCE_LABEL: Record<PaymentSource, string> = {
  BANK_1: 'UIB',
  BANK_2: 'Attijari',
  PETTY_CASH: 'Petty Cash',
  PERSONAL_FUNDS: "Member's own money",
  MEMBER_HELD: 'LC money a member holds',
  MEMBER_ADVANCE: 'LC money given to a member',
};

export type TxType = 'INCOME' | 'EXPENSE';
export type TxStatus = 'DRAFT' | 'PENDING' | 'DONE' | 'VOIDED';

export interface PersonRef {
  id: string;
  fullName: string;
  type?: 'LC_MEMBER' | 'OTHER';
}

export interface UserRef {
  id: string;
  fullName: string;
  role?: string;
}

export interface AccountRef {
  id: string;
  name: string;
  classification: string;
}

export interface AccountNode extends AccountRef {
  isPostable: boolean;
  isRefund: boolean;
  children: AccountNode[];
}

export interface Transaction {
  id: string;
  type: TxType;
  isRefund: boolean;
  amount: string;
  date: string;
  account: AccountRef;
  description: string | null;
  paymentSource: PaymentSource | null;
  paymentMethod: PaymentMethod | null;
  status: TxStatus;
  responsibleUser: UserRef;
  hasProof: boolean;
  createdAt: string;
  updatedAt: string;
  payer?: PersonRef | null;
  receivedBy?: PersonRef | null;
  payee?: PersonRef | null;
  paidBy?: PersonRef | null;
}

export interface JournalLine {
  account: string;
  person: string | null;
  debit: string;
  credit: string;
}

export interface JournalEntry {
  id: string;
  entryDate: string;
  description: string;
  reversesEntryId: string | null;
  reversalReason: string | null;
  lines: JournalLine[];
}

export interface TransactionDetail extends Transaction {
  pendingApprovals: { id: string; type: string; status: string; requestedBy?: UserRef; createdAt?: string }[];
  journalEntries: JournalEntry[];
  auditHistory: { action: string; actor: UserRef | null; at: string; before: unknown; after: unknown }[];
}

export interface Paged<T> {
  items: T[];
  page: number;
  pageSize: number;
  total: number;
}

/** Short name of a chart account: "LC | Overhead Costs: (Office)" → "Office". */
export function shortAccount(name: string): string {
  const clean = name.replace(/\s*\(contra account\)/i, '');
  const afterColon = clean.includes(':') ? clean.split(':').slice(1).join(':') : clean.replace(/^LC \| /, '');
  return afterColon.replace(/^[\s(]+|[)\s]+$/g, '') || name;
}

export function accountGroup(name: string): string {
  const m = /^LC \| ([^:]+)/.exec(name);
  return m ? m[1].trim() : '';
}

/** Flattens postable accounts of a tree, keeping each one's group. */
export function postable(nodes: AccountNode[], group = ''): (AccountNode & { group: string })[] {
  return nodes.flatMap((n) =>
    n.isPostable ? [{ ...n, group: group || accountGroup(n.name) }] : postable(n.children, accountGroup(n.name) || group),
  );
}

export const PERSON_TYPE_LABEL = { LC_MEMBER: 'LC member', OTHER: 'Other' } as const;

export function counterpartyLabel(t: Transaction): PersonRef | null | undefined {
  return t.type === 'INCOME' ? t.payer : t.payee;
}

export function memberOf(t: Transaction): PersonRef | null | undefined {
  return t.type === 'INCOME' ? t.receivedBy : t.paidBy;
}

/** Where the money went or came from, in words. */
export function methodText(t: Pick<Transaction, 'paymentSource' | 'paymentMethod'>, member?: PersonRef | null): string {
  if (t.paymentSource === 'MEMBER_ADVANCE') return `LC money given to ${member?.fullName ?? 'a member'}`;
  if (t.paymentSource === 'MEMBER_HELD') return `Cash held by ${member?.fullName ?? 'a member'}`;
  if (t.paymentSource === 'PERSONAL_FUNDS') return `${member?.fullName ?? 'A member'}'s own money`;
  if (t.paymentMethod) return t.paymentMethod === 'CASH' ? (member ? `Cash · ${member.fullName}` : 'Petty Cash') : METHOD_LABEL[t.paymentMethod];
  return '—';
}
