import { MovementNature, MovementType as M, Prisma } from '@prisma/client';
import type { LineInput } from '../ledger/ledger.validation';
import type { TreasuryLocation } from './locations';

/** Accounts the treasury posting rules use, by systemKey -> id. */
export const MOVEMENT_ACCOUNT_KEYS = [
  'BANK_1',
  'BANK_2',
  'PETTY_CASH',
  'MEMBER_HELD_FUNDS',
  'OWED_TO_MEMBERS',
  'MEMBER_ADVANCES',
  'LOANS_PAYABLE',
  'TREASURY_CORRECTIONS',
  'OPENING_BALANCE_EQUITY',
  'CASH_SHORTAGE',
] as const;
export type MovementAccountKey = (typeof MOVEMENT_ACCOUNT_KEYS)[number];
export type MovementAccounts = Readonly<Record<MovementAccountKey, string>>;

/** One side of a two-line entry: an account, optionally for a person. */
type Side = { accountId: string; personId: string | null };

export interface PostableMovement {
  type: M;
  nature: MovementNature | null;
  amount: Prisma.Decimal;
  from: TreasuryLocation | null;
  to: TreasuryLocation | null;
  /** Member (handover/reimbursement/advance) or lender (loan). */
  personId: string | null;
}

/**
 * Journal lines for a treasury movement. None of these touch a P&L account:
 *
 * | Movement                       | Debit                    | Credit                   |
 * |--------------------------------|--------------------------|--------------------------|
 * | TRANSFER A -> B                | B                        | A                        |
 * | DEPOSIT, LOAN                  | location                 | Loans payable [lender]   |
 * | WITHDRAWAL, LOAN (repayment)   | Loans payable [lender]   | location                 |
 * | DEPOSIT, CORRECTION            | location                 | Suspense                 |
 * | WITHDRAWAL, CORRECTION         | Suspense                 | location                 |
 * | MEMBER_HANDOVER                | location                 | Member-held funds [m]    |
 * | MEMBER_REIMBURSEMENT           | Owed to members [m]      | location                 |
 * | ADVANCE_TO_MEMBER              | Member advances [m]      | location                 |
 * | ADVANCE_RETURN                 | location                 | Member advances [m]      |
 * | OPENING_BALANCE                | location                 | Opening balance equity   |
 * | TERM_OPENING (up, `to`)        | location                 | Opening balance equity   |
 * | TERM_OPENING (down, `from`)    | Opening balance equity   | location                 |
 */
export function buildMovementLines(
  m: PostableMovement,
  accounts: MovementAccounts,
): LineInput[] {
  const amount = m.amount.toFixed(3);
  const loc = (l: TreasuryLocation | null): Side => ({
    accountId: accounts[need(l, 'location')],
    personId: null,
  });
  const control = (
    key: MovementAccountKey,
    personId: string | null = m.personId,
  ): Side => ({
    accountId: accounts[key],
    personId,
  });
  const entry = (debit: Side, credit: Side): LineInput[] => [
    { ...debit, debit: amount },
    { ...credit, credit: amount },
  ];

  switch (m.type) {
    case M.TRANSFER:
      return entry(loc(m.to), loc(m.from));
    case M.DEPOSIT:
      return entry(loc(m.to), depositOrWithdrawalCounterpart(m, control));
    case M.WITHDRAWAL:
      return entry(depositOrWithdrawalCounterpart(m, control), loc(m.from));
    case M.MEMBER_HANDOVER:
      return entry(
        loc(m.to),
        control('MEMBER_HELD_FUNDS', need(m.personId, 'member')),
      );
    case M.MEMBER_REIMBURSEMENT:
      return entry(
        control('OWED_TO_MEMBERS', need(m.personId, 'member')),
        loc(m.from),
      );
    case M.ADVANCE_TO_MEMBER:
      return entry(
        control('MEMBER_ADVANCES', need(m.personId, 'member')),
        loc(m.from),
      );
    case M.ADVANCE_RETURN:
      return entry(
        loc(m.to),
        control('MEMBER_ADVANCES', need(m.personId, 'member')),
      );
    case M.OPENING_BALANCE:
      return entry(loc(m.to), control('OPENING_BALANCE_EQUITY', null));
    // V42: a new term starts from a new value; only the difference to the books posts.
    case M.TERM_OPENING:
      return m.to
        ? entry(loc(m.to), control('OPENING_BALANCE_EQUITY', null))
        : entry(control('OPENING_BALANCE_EQUITY', null), loc(m.from));
  }
}

/** Confirmed cash shortage (spec §6.3): the one treasury entry that DOES hit P&L, as a loss. */
export function buildShortageLines(
  location: TreasuryLocation,
  amount: Prisma.Decimal,
  accounts: MovementAccounts,
): LineInput[] {
  const a = amount.toFixed(3);
  return [
    { accountId: accounts.CASH_SHORTAGE, personId: null, debit: a },
    { accountId: accounts[location], personId: null, credit: a },
  ];
}

function depositOrWithdrawalCounterpart(
  m: PostableMovement,
  control: (
    key: MovementAccountKey,
    personId?: string | null,
  ) => { accountId: string; personId: string | null },
) {
  switch (m.nature) {
    case MovementNature.LOAN:
      return control('LOANS_PAYABLE', need(m.personId, 'lender'));
    case MovementNature.CORRECTION:
      return control('TREASURY_CORRECTIONS', null);
    default:
      throw new Error(`${m.type} needs a nature (LOAN or CORRECTION)`);
  }
}

function need<T>(value: T | null, what: string): T {
  if (value === null) throw new Error(`This movement requires a ${what}`);
  return value;
}
