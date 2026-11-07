import {
  AccountClassification as C,
  MovementType as M,
  PaymentSource as S,
  Prisma,
  TransactionType as T,
} from '@prisma/client';
import { BadRequestException } from '@nestjs/common';
import {
  buildMovementLines,
  MovementAccounts,
} from '../treasury/movement-posting';
import { buildJournalLines } from './posting';
import {
  checkTransactionRules,
  methodFromSource,
  PaymentMethod,
  sourceFromMethod,
} from './transaction-rules';
import { resolvePayment } from './transactions.service';

/**
 * Payment method Bank 1 / Bank 2 / Cash + optional member (VP decision V1, gap analysis §3,
 * decision A14). The ledger is unchanged: the method only picks the PaymentSource.
 */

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
  CASH_SHORTAGE: 'shortage',
};
const PNL = 'pnl';
const AMOUNT = new Prisma.Decimal('798.180');

type Line = {
  accountId: string;
  personId: string | null;
  debit?: string;
  credit?: string;
};

/** Sum of debits minus credits per account (and person), over any number of entries. */
function balances(lines: Line[]): Map<string, Prisma.Decimal> {
  const out = new Map<string, Prisma.Decimal>();
  for (const l of lines) {
    const key = `${l.accountId}|${l.personId ?? ''}`;
    const v = new Prisma.Decimal(l.debit ?? 0).minus(l.credit ?? 0);
    out.set(key, (out.get(key) ?? new Prisma.Decimal(0)).plus(v));
  }
  return out;
}
const pnlOf = (lines: Line[]) =>
  lines
    .filter((l) => l.accountId === PNL)
    .reduce(
      (acc, l) => acc.plus(l.debit ?? 0).minus(l.credit ?? 0),
      new Prisma.Decimal(0),
    );
function expectBalanced(lines: Line[]) {
  const d = lines.reduce((a, l) => a.plus(l.debit ?? 0), new Prisma.Decimal(0));
  const c = lines.reduce(
    (a, l) => a.plus(l.credit ?? 0),
    new Prisma.Decimal(0),
  );
  expect(d.equals(c)).toBe(true);
  expect(d.isZero()).toBe(false);
}
const postTx = (
  type: T,
  classification: C,
  source: S,
  memberId: string | null,
) =>
  buildJournalLines(
    {
      type,
      classification,
      paymentSource: source,
      memberId,
      accountId: PNL,
      amount: AMOUNT,
    },
    accounts,
  ) as Line[];

// The six rows of gap analysis §3: type, method, member, source, debit, credit.
const ROWS: [T, PaymentMethod, string | null, S, string, string][] = [
  [T.INCOME, 'BANK_1', null, S.BANK_1, 'bank1', PNL],
  [T.INCOME, 'BANK_2', null, S.BANK_2, 'bank2', PNL],
  [T.INCOME, 'CASH', null, S.PETTY_CASH, 'petty', PNL],
  [T.INCOME, 'CASH', 'ali', S.MEMBER_HELD, 'held', PNL],
  [T.EXPENSE, 'BANK_1', null, S.BANK_1, PNL, 'bank1'],
  [T.EXPENSE, 'BANK_2', null, S.BANK_2, PNL, 'bank2'],
  [T.EXPENSE, 'CASH', null, S.PETTY_CASH, PNL, 'petty'],
  [T.EXPENSE, 'CASH', 'ali', S.PERSONAL_FUNDS, PNL, 'owed'],
];

describe('sourceFromMethod (gap analysis §3)', () => {
  it.each(ROWS)(
    '%s via %s, member %s -> %s',
    (type, method, member, source) => {
      expect(sourceFromMethod(type, method, member)).toBe(source);
    },
  );

  it('A14: an expense paid by a member is always PERSONAL_FUNDS, never MEMBER_HELD', () => {
    expect(sourceFromMethod(T.EXPENSE, 'CASH', 'ali')).toBe(S.PERSONAL_FUNDS);
  });

  it.each(['BANK_1', 'BANK_2'] as const)(
    '%s with a member is rejected',
    (m) => {
      expect(() => sourceFromMethod(T.INCOME, m, 'ali')).toThrow(/no member/);
      expect(() => sourceFromMethod(T.EXPENSE, m, 'ali')).toThrow(/no member/);
    },
  );

  it('no method yet (Draft) -> no source', () => {
    expect(sourceFromMethod(T.INCOME, null, null)).toBeNull();
    expect(sourceFromMethod(T.EXPENSE, null, 'ali')).toBeNull();
  });

  it('every derived source is allowed for its type by the §4 rules', () => {
    for (const [type, method, member] of ROWS) {
      const source = sourceFromMethod(type, method, member);
      const problems = checkTransactionRules({
        type,
        classification: type === T.INCOME ? C.REVENUE : C.EXPENSE,
        paymentSource: source,
        counterpartyId: 'payer',
        memberId: member,
        done: true,
      });
      expect(problems).toEqual([]);
    }
  });
});

describe('methodFromSource (display of any record, old ones included)', () => {
  it.each([
    [S.BANK_1, 'BANK_1'],
    [S.BANK_2, 'BANK_2'],
    [S.PETTY_CASH, 'CASH'],
    [S.MEMBER_HELD, 'CASH'],
    [S.PERSONAL_FUNDS, 'CASH'],
    [S.MEMBER_ADVANCE, 'CASH'],
  ])('%s -> %s', (source, method) => {
    expect(methodFromSource(source)).toBe(method);
  });
  it('none -> none', () => expect(methodFromSource(null)).toBeNull());
});

describe('posting each mapped row: one balanced entry, ledger unchanged', () => {
  it.each(ROWS)(
    '%s via %s, member %s (%s): Dr %s / Cr %s',
    (type, method, member, _s, debit, credit) => {
      const source = sourceFromMethod(type, method, member)!;
      const classification = type === T.INCOME ? C.REVENUE : C.EXPENSE;
      const lines = postTx(type, classification, source, member);
      expectBalanced(lines);
      expect(lines).toHaveLength(2);
      expect(lines[0]).toMatchObject({ accountId: debit, debit: '798.180' });
      expect(lines[1]).toMatchObject({ accountId: credit, credit: '798.180' });
    },
  );

  it.each(ROWS.filter((r) => r[0] === T.INCOME))(
    'refund (contra-revenue) via %s/%s, member %s swaps the sides',
    (type, method, member, _s, location) => {
      const source = sourceFromMethod(type, method, member)!;
      const lines = postTx(type, C.CONTRA_REVENUE, source, member);
      expectBalanced(lines);
      expect(lines[0]).toMatchObject({ accountId: PNL });
      expect(lines[1]).toMatchObject({ accountId: location });
    },
  );
});

describe('count once: handover and reimbursement have no P&L effect', () => {
  it('income collected by a member, then handed over to Bank 1', () => {
    const income = postTx(
      T.INCOME,
      C.REVENUE,
      sourceFromMethod(T.INCOME, 'CASH', 'ali')!,
      'ali',
    );
    const handover = buildMovementLines(
      {
        type: M.MEMBER_HANDOVER,
        nature: null,
        amount: AMOUNT,
        from: null,
        to: 'BANK_1',
        personId: 'ali',
      },
      accounts,
    ) as Line[];
    expectBalanced(income);
    expectBalanced(handover);
    expect(pnlOf(handover).isZero()).toBe(true);
    const all = balances([...income, ...handover]);
    expect(pnlOf([...income, ...handover]).toFixed(3)).toBe('-798.180'); // revenue once
    expect(all.get('held|ali')!.isZero()).toBe(true);
    expect(all.get('bank1|')!.toFixed(3)).toBe('798.180');
  });

  it('expense paid by a member, then reimbursed from Petty Cash', () => {
    const expense = postTx(
      T.EXPENSE,
      C.EXPENSE,
      sourceFromMethod(T.EXPENSE, 'CASH', 'ali')!,
      'ali',
    );
    const reimbursement = buildMovementLines(
      {
        type: M.MEMBER_REIMBURSEMENT,
        nature: null,
        amount: AMOUNT,
        from: 'PETTY_CASH',
        to: null,
        personId: 'ali',
      },
      accounts,
    ) as Line[];
    expectBalanced(expense);
    expectBalanced(reimbursement);
    expect(pnlOf(reimbursement).isZero()).toBe(true);
    const all = balances([...expense, ...reimbursement]);
    expect(pnlOf([...expense, ...reimbursement]).toFixed(3)).toBe('798.180'); // expense once
    expect(all.get('owed|ali')!.isZero()).toBe(true);
    expect(all.get('petty|')!.toFixed(3)).toBe('-798.180');
  });
});

describe('resolvePayment (service input -> stored source and member)', () => {
  it('without paymentMethod keeps the legacy paymentSource path', () => {
    expect(
      resolvePayment(T.EXPENSE, { paymentSource: S.MEMBER_ADVANCE }, 'ali'),
    ).toEqual({
      paymentSource: S.MEMBER_ADVANCE,
      memberId: 'ali',
    });
    expect(resolvePayment(T.EXPENSE, {}, 'ali')).toEqual({
      paymentSource: undefined,
      memberId: 'ali',
    });
  });

  it('derives the source from method and the effective member', () => {
    expect(
      resolvePayment(
        T.EXPENSE,
        { paymentMethod: 'CASH', paidByMemberId: 'ali' },
        'ali',
      ),
    ).toEqual({ paymentSource: S.PERSONAL_FUNDS, memberId: 'ali' });
    expect(resolvePayment(T.INCOME, { paymentMethod: 'CASH' }, 'ali')).toEqual({
      paymentSource: S.MEMBER_HELD,
      memberId: 'ali',
    });
    expect(resolvePayment(T.INCOME, { paymentMethod: null }, null)).toEqual({
      paymentSource: null,
      memberId: null,
    });
  });

  it('choosing a bank clears a member kept from before', () => {
    expect(
      resolvePayment(T.INCOME, { paymentMethod: 'BANK_2' }, 'ali'),
    ).toEqual({
      paymentSource: S.BANK_2,
      memberId: null,
    });
  });

  it('rejects a bank sent together with a member', () => {
    expect(() =>
      resolvePayment(
        T.INCOME,
        { paymentMethod: 'BANK_1', receivedByMemberId: 'ali' },
        'ali',
      ),
    ).toThrow(BadRequestException);
  });

  it('rejects paymentMethod and paymentSource together', () => {
    expect(() =>
      resolvePayment(
        T.INCOME,
        { paymentMethod: 'CASH', paymentSource: S.PETTY_CASH },
        null,
      ),
    ).toThrow(BadRequestException);
  });
});

describe('Draft: a member before choosing a method is allowed', () => {
  it('passes the rules when not Done, fails when Done', () => {
    const input = {
      type: T.EXPENSE,
      classification: C.EXPENSE,
      paymentSource: null,
      counterpartyId: null,
      memberId: 'ali',
    };
    expect(checkTransactionRules({ ...input, done: false })).toEqual([]);
    expect(checkTransactionRules({ ...input, done: true })).toContain(
      'A Done transaction needs a payment source',
    );
  });
});
