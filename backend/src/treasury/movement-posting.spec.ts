import { MovementNature as N, MovementType as M, Prisma } from '@prisma/client';
import {
  buildMovementLines,
  buildShortageLines,
  MovementAccounts,
  PostableMovement,
} from './movement-posting';

const accounts: MovementAccounts = {
  BANK_1: 'bank1',
  BANK_2: 'bank2',
  PETTY_CASH: 'petty',
  MEMBER_HELD_FUNDS: 'held',
  OWED_TO_MEMBERS: 'owed',
  MEMBER_ADVANCES: 'advances',
  LOANS_PAYABLE: 'loans',
  TREASURY_CORRECTIONS: 'suspense',
  OPENING_BALANCE_EQUITY: 'equity',
  CASH_SHORTAGE: 'shortage-PNL',
};

const base: PostableMovement = {
  type: M.TRANSFER,
  nature: null,
  amount: new Prisma.Decimal('200'),
  from: null,
  to: null,
  personId: null,
};
const lines = (m: Partial<PostableMovement>) =>
  buildMovementLines({ ...base, ...m }, accounts);
const dr = (accountId: string, personId: string | null = null) => ({
  accountId,
  personId,
  debit: '200.000',
});
const cr = (accountId: string, personId: string | null = null) => ({
  accountId,
  personId,
  credit: '200.000',
});

describe('buildMovementLines', () => {
  it('transfer Bank 1 -> Bank 2', () => {
    expect(lines({ type: M.TRANSFER, from: 'BANK_1', to: 'BANK_2' })).toEqual([
      dr('bank2'),
      cr('bank1'),
    ]);
  });

  it('transfer bank -> petty cash', () => {
    expect(
      lines({ type: M.TRANSFER, from: 'BANK_1', to: 'PETTY_CASH' }),
    ).toEqual([dr('petty'), cr('bank1')]);
  });

  it('loan received into Bank 1 -> Loans payable for the lender', () => {
    expect(
      lines({
        type: M.DEPOSIT,
        nature: N.LOAN,
        to: 'BANK_1',
        personId: 'lender',
      }),
    ).toEqual([dr('bank1'), cr('loans', 'lender')]);
  });

  it('loan repaid from Bank 2', () => {
    expect(
      lines({
        type: M.WITHDRAWAL,
        nature: N.LOAN,
        from: 'BANK_2',
        personId: 'lender',
      }),
    ).toEqual([dr('loans', 'lender'), cr('bank2')]);
  });

  it('correction deposit / withdrawal use the suspense account', () => {
    expect(
      lines({ type: M.DEPOSIT, nature: N.CORRECTION, to: 'BANK_1' }),
    ).toEqual([dr('bank1'), cr('suspense')]);
    expect(
      lines({ type: M.WITHDRAWAL, nature: N.CORRECTION, from: 'BANK_1' }),
    ).toEqual([dr('suspense'), cr('bank1')]);
  });

  it('member handover: member-held funds -> location', () => {
    expect(
      lines({ type: M.MEMBER_HANDOVER, to: 'PETTY_CASH', personId: 'ali' }),
    ).toEqual([dr('petty'), cr('held', 'ali')]);
  });

  it('member reimbursement: settles owed to member from a location', () => {
    expect(
      lines({ type: M.MEMBER_REIMBURSEMENT, from: 'BANK_1', personId: 'sara' }),
    ).toEqual([dr('owed', 'sara'), cr('bank1')]);
  });

  it('advance to member and its return', () => {
    expect(
      lines({ type: M.ADVANCE_TO_MEMBER, from: 'PETTY_CASH', personId: 'm' }),
    ).toEqual([dr('advances', 'm'), cr('petty')]);
    expect(
      lines({ type: M.ADVANCE_RETURN, to: 'BANK_1', personId: 'm' }),
    ).toEqual([dr('bank1'), cr('advances', 'm')]);
  });

  it('opening balance -> opening balance equity', () => {
    expect(lines({ type: M.OPENING_BALANCE, to: 'BANK_2' })).toEqual([
      dr('bank2'),
      cr('equity'),
    ]);
  });

  it('NO movement type ever produces a P&L line', () => {
    const all: Partial<PostableMovement>[] = [
      { type: M.TRANSFER, from: 'BANK_1', to: 'BANK_2' },
      { type: M.DEPOSIT, nature: N.LOAN, to: 'BANK_1', personId: 'l' },
      { type: M.DEPOSIT, nature: N.CORRECTION, to: 'BANK_1' },
      { type: M.WITHDRAWAL, nature: N.LOAN, from: 'BANK_1', personId: 'l' },
      { type: M.WITHDRAWAL, nature: N.CORRECTION, from: 'BANK_1' },
      { type: M.MEMBER_HANDOVER, to: 'BANK_1', personId: 'm' },
      { type: M.MEMBER_REIMBURSEMENT, from: 'BANK_1', personId: 'm' },
      { type: M.ADVANCE_TO_MEMBER, from: 'BANK_1', personId: 'm' },
      { type: M.ADVANCE_RETURN, to: 'BANK_1', personId: 'm' },
      { type: M.OPENING_BALANCE, to: 'BANK_1' },
      { type: M.TERM_OPENING, to: 'BANK_1' },
      { type: M.TERM_OPENING, from: 'BANK_2' },
    ];
    // every type covered (deposit/withdrawal and term opening twice)
    expect(all.length).toBe(Object.keys(M).length + 3);
    for (const m of all) {
      expect(lines(m).map((l) => l.accountId)).not.toContain('shortage-PNL');
    }
  });

  it('refuses incomplete movements (bug guards)', () => {
    expect(() => lines({ type: M.TRANSFER, from: 'BANK_1' })).toThrow(
      /location/,
    );
    expect(() => lines({ type: M.MEMBER_HANDOVER, to: 'BANK_1' })).toThrow(
      /member/,
    );
    expect(() => lines({ type: M.DEPOSIT, to: 'BANK_1' })).toThrow(/nature/);
    expect(() =>
      lines({ type: M.DEPOSIT, nature: N.LOAN, to: 'BANK_1' }),
    ).toThrow(/lender/);
  });
});

describe('buildShortageLines', () => {
  it('confirmed shortage: Cash Shortage / Theft (loss) and the location decreases', () => {
    expect(
      buildShortageLines('PETTY_CASH', new Prisma.Decimal(50), accounts),
    ).toEqual([
      { accountId: 'shortage-PNL', personId: null, debit: '50.000' },
      { accountId: 'petty', personId: null, credit: '50.000' },
    ]);
  });

  it('V42: a new term starting value posts only the difference, against opening balance equity', () => {
    // Up: the location grows; down: it shrinks. Never a P&L line.
    expect(lines({ type: M.TERM_OPENING, to: 'BANK_1' })).toEqual([
      dr('bank1'),
      cr('equity'),
    ]);
    expect(lines({ type: M.TERM_OPENING, from: 'BANK_2' })).toEqual([
      dr('equity'),
      cr('bank2'),
    ]);
  });
});
