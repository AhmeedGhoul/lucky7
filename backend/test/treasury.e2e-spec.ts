import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser, pnlTotals } from './helpers';

/** Frozen "now", after every date other test files use, so "as of today" includes everything. */
const NOW = new Date('2026-12-31T10:00:00Z');

const OFFICE = 'LC | Overhead Costs: (Office)';
const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';
const IGV_REFUNDS =
  'LC | Direct Revenue: iGV Refunds & Returns (contra account)';

type Body = Record<string, unknown>;
type Location = 'BANK_1' | 'BANK_2' | 'PETTY_CASH';

/**
 * Spec §5.2–5.4 and §6: treasury movements, member settlements and reconciliation.
 * Every test compares a before/after snapshot of P&L and balances: movements must leave
 * the P&L unchanged (only a confirmed cash shortage is a P&L loss).
 */
describe('Treasury (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const post = (path: string, body: Body, user: TestUser = vp) =>
    http().post(path).set(user.auth).send(body);
  const postOk = async (
    path: string,
    body: Body,
    user: TestUser = vp,
    status = 201,
  ) => (await post(path, body, user).expect(status)).body as Body;
  const message = (r: { body: unknown }) => {
    const b = r.body as { message: string; details?: string[] };
    return b.details?.join(' | ') ?? b.message;
  };

  const balance = (key: string, personId?: string) =>
    ledger.accountBalance(key, { personId });

  async function snapshot(personId?: string) {
    const pnl = await pnlTotals(app);
    const zero = new Prisma.Decimal(0);
    return {
      revenue: pnl.netRevenue,
      expenses: pnl.expenses,
      bank1: await balance('BANK_1'),
      bank2: await balance('BANK_2'),
      petty: await balance('PETTY_CASH'),
      held: personId ? await balance('MEMBER_HELD_FUNDS', personId) : zero,
      owed: personId ? await balance('OWED_TO_MEMBERS', personId) : zero,
      advances: personId ? await balance('MEMBER_ADVANCES', personId) : zero,
      loans: personId ? await balance('LOANS_PAYABLE', personId) : zero,
      suspense: await balance('TREASURY_CORRECTIONS'),
      shortage: await balance('CASH_SHORTAGE'),
    };
  }
  type Snapshot = Awaited<ReturnType<typeof snapshot>>;
  function delta(before: Snapshot, after: Snapshot) {
    const out = {} as Record<keyof Snapshot, string>;
    for (const k of Object.keys(before) as (keyof Snapshot)[])
      out[k] = after[k].minus(before[k]).toFixed(3);
    return out;
  }
  const NO_CHANGE: Record<keyof Snapshot, string> = {
    revenue: '0.000',
    expenses: '0.000',
    bank1: '0.000',
    bank2: '0.000',
    petty: '0.000',
    held: '0.000',
    owed: '0.000',
    advances: '0.000',
    loans: '0.000',
    suspense: '0.000',
    shortage: '0.000',
  };

  // ─── helpers that create the situations the tests need ───

  async function personalExpense(
    memberId: string,
    amount: string,
  ): Promise<string> {
    const supplier = await data.other();
    const tx = await postOk('/transactions', {
      type: 'EXPENSE',
      amount,
      accountId: acc[OFFICE],
      paymentSource: 'PERSONAL_FUNDS',
      paidByMemberId: memberId,
      payeeId: supplier.id,
      status: 'DONE',
    });
    return tx.id as string;
  }

  async function memberCollects(
    memberId: string,
    amount: string,
  ): Promise<void> {
    const participant = await data.other('Participant');
    await postOk('/transactions', {
      type: 'INCOME',
      amount,
      accountId: acc[IGTA_FEE],
      paymentSource: 'MEMBER_HELD',
      receivedByMemberId: memberId,
      payerId: participant.id,
      status: 'DONE',
    });
  }

  /** Brings a location to exactly `target` using P&L-neutral movements. */
  async function setBalance(location: Location, target: string): Promise<void> {
    const current = await balance(location);
    const diff = new Prisma.Decimal(target).minus(current);
    if (diff.greaterThan(0)) {
      await data.fund(vp, location, diff.toFixed(3));
    } else if (diff.lessThan(0)) {
      const other: Location = location === 'BANK_1' ? 'BANK_2' : 'BANK_1';
      await postOk('/treasury/transfers', {
        fromLocation: location,
        toLocation: other,
        amount: diff.abs().toFixed(3),
      });
    }
    expect((await balance(location)).toFixed(3)).toBe(
      new Prisma.Decimal(target).toFixed(3),
    );
  }

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    ledger = app.get(LedgerService);
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    for (const location of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
      await data.fund(vp, location);
  });

  afterAll(async () => {
    await app.close();
  });

  // ─────────────── §18 acceptance rows ───────────────

  describe('§18 acceptance', () => {
    it('Reimburse member → selected treasury decreases; amount owed to member decreases; P&L unchanged', async () => {
      const sara = await data.member('Sara');
      const expenseId = await personalExpense(sara.id, '100');
      const before = await snapshot(sara.id);

      const r = await postOk('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: expenseId }],
      });
      expect(r).toMatchObject({
        type: 'MEMBER_REIMBURSEMENT',
        amount: '100.000',
        allocations: [{ transactionId: expenseId, amount: '100.000' }],
      });
      expect(delta(before, await snapshot(sara.id))).toEqual({
        ...NO_CHANGE,
        bank1: '-100.000',
        owed: '-100.000',
      });
    });

    it('Member hands over collected money → member-held decreases; selected treasury increases; P&L unchanged', async () => {
      const ali = await data.member('Ali');
      await memberCollects(ali.id, '150');
      const before = await snapshot(ali.id);

      await postOk('/treasury/handovers', {
        memberId: ali.id,
        toLocation: 'PETTY_CASH',
        amount: '150',
      });
      expect(delta(before, await snapshot(ali.id))).toEqual({
        ...NO_CHANGE,
        held: '-150.000',
        petty: '150.000',
      });
    });

    it('Transfer Bank 1 to Bank 2 → Bank 1 decreases and Bank 2 increases; P&L unchanged', async () => {
      const before = await snapshot();
      await postOk('/treasury/transfers', {
        fromLocation: 'BANK_1',
        toLocation: 'BANK_2',
        amount: '200',
      });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '-200.000',
        bank2: '200.000',
      });
    });

    it('Transfer bank to petty cash → bank decreases and Petty Cash increases; P&L unchanged', async () => {
      const before = await snapshot();
      await postOk('/treasury/transfers', {
        fromLocation: 'BANK_2',
        toLocation: 'PETTY_CASH',
        amount: '80.500',
      });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank2: '-80.500',
        petty: '80.500',
      });
    });

    it('Advance to member → member advance increases; no expense until actual spending is recorded', async () => {
      const m = await data.member('Advance holder');
      const s0 = await snapshot(m.id);

      await postOk('/treasury/advances', {
        memberId: m.id,
        fromLocation: 'PETTY_CASH',
        amount: '200',
      });
      const s1 = await snapshot(m.id);
      expect(delta(s0, s1)).toEqual({
        ...NO_CHANGE,
        advances: '200.000',
        petty: '-200.000',
      });

      // The member reports what they actually spent: NOW it is an expense.
      const supplier = await data.other();
      await postOk('/transactions', {
        type: 'EXPENSE',
        amount: '120',
        accountId: acc[OFFICE],
        paymentSource: 'MEMBER_ADVANCE',
        paidByMemberId: m.id,
        payeeId: supplier.id,
        status: 'DONE',
      });
      const s2 = await snapshot(m.id);
      expect(delta(s1, s2)).toEqual({
        ...NO_CHANGE,
        expenses: '120.000',
        advances: '-120.000',
      });

      // The unused 80 comes back: the advance is settled.
      await postOk('/treasury/advance-returns', {
        memberId: m.id,
        toLocation: 'BANK_1',
        amount: '80',
      });
      const s3 = await snapshot(m.id);
      expect(delta(s2, s3)).toEqual({
        ...NO_CHANGE,
        advances: '-80.000',
        bank1: '80.000',
      });
      expect(s3.advances.toFixed(3)).toBe('0.000');
    });

    it('Cash shortage 500 book / 450 counted → 50 TND loss under Cash Shortage / Theft; Petty Cash −50', async () => {
      await setBalance('PETTY_CASH', '500');
      const before = await snapshot();

      const rec = await postOk('/treasury/reconciliations', {
        location: 'PETTY_CASH',
        countedBalance: '450',
      });
      expect(rec).toMatchObject({
        expectedBalance: '500.000',
        countedBalance: '450.000',
        difference: '-50.000',
        status: 'UNDER_INVESTIGATION',
      });
      // Not confirmed yet: nothing is posted ("do not silently write off").
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);

      const confirmed = await postOk(
        `/treasury/reconciliations/${rec.id as string}/confirm-shortage`,
        { resolution: 'Cash box found short after the event' },
        vp,
        200,
      );
      expect(confirmed).toMatchObject({
        status: 'CONFIRMED_SHORTAGE',
        reviewer: { id: vp.id },
      });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        expenses: '50.000',
        shortage: '50.000',
        petty: '-50.000',
      });
    });

    it('Participant payment handover → member-held decreases, treasury increases; no second income', async () => {
      const m = await data.member();
      const s0 = await snapshot(m.id);
      await memberCollects(m.id, '320'); // e.g. an iGTa Mid fee paid to a member
      await postOk('/treasury/handovers', {
        memberId: m.id,
        toLocation: 'BANK_2',
        amount: '320',
      });
      expect(delta(s0, await snapshot(m.id))).toEqual({
        ...NO_CHANGE,
        revenue: '320.000',
        bank2: '320.000',
      });
    });
  });

  // ─────────────── Deposits and withdrawals (§6.2) ───────────────

  describe('deposits and withdrawals need a real nature', () => {
    it.each(['deposits', 'withdrawals'])(
      '%s refuse Petty Cash as the location (VP decision V4)',
      async (path) => {
        const lender = await data.other();
        const r = await post(`/treasury/${path}`, {
          location: 'PETTY_CASH',
          amount: '5',
          nature: 'LOAN',
          lenderId: lender.id,
        }).expect(400);
        expect(message(r)).toBe(
          'Petty Cash cannot be the location of a deposit or withdrawal (VP decision V4); use a transfer',
        );
      },
    );

    it('LOAN: deposit raises the bank and Loans payable for the lender; repayment cannot exceed what is owed', async () => {
      const lender = await data.other('Alumni lender');
      const before = await snapshot(lender.id);
      await postOk('/treasury/deposits', {
        location: 'BANK_2',
        amount: '300',
        nature: 'LOAN',
        lenderId: lender.id,
      });
      expect(delta(before, await snapshot(lender.id))).toEqual({
        ...NO_CHANGE,
        bank2: '300.000',
        loans: '300.000',
      });

      const tooMuch = await post('/treasury/withdrawals', {
        location: 'BANK_2',
        amount: '500',
        nature: 'LOAN',
        lenderId: lender.id,
      }).expect(400);
      expect(message(tooMuch)).toBe(
        'Insufficient loan owed by the LC for Alumni lender (book 300.000, requested 500.000)',
      );

      await postOk('/treasury/withdrawals', {
        location: 'BANK_2',
        amount: '300',
        nature: 'LOAN',
        lenderId: lender.id,
      });
      expect(delta(before, await snapshot(lender.id))).toEqual(NO_CHANGE);

      await post('/treasury/deposits', {
        location: 'BANK_2',
        amount: '1',
        nature: 'LOAN',
      }).expect(400); // no lender
    });

    it('CORRECTION: needs a reason; goes to the suspense account shown on /balances', async () => {
      await post('/treasury/deposits', {
        location: 'BANK_1',
        amount: '20',
        nature: 'CORRECTION',
      }).expect(400);
      const before = await snapshot();
      await postOk('/treasury/deposits', {
        location: 'BANK_1',
        amount: '20',
        nature: 'CORRECTION',
        reason: 'Unexplained bank credit, under review',
      });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '20.000',
        suspense: '20.000',
      });

      const balances = (
        await http().get('/treasury/balances').set(fm.auth).expect(200)
      ).body as Body;
      expect(balances.correctionsSuspense).toBe(
        (await balance('TREASURY_CORRECTIONS')).toFixed(3),
      );
    });

    it('a revenue deposit or an expense withdrawal is redirected to the transaction book', async () => {
      const r1 = await post('/treasury/deposits', {
        location: 'BANK_1',
        amount: '10',
        nature: 'REVENUE',
      }).expect(400);
      expect(message(r1)).toMatch(
        /record it in the transaction book \(POST \/transactions\)/,
      );
      const r2 = await post('/treasury/withdrawals', {
        location: 'BANK_1',
        amount: '10',
        nature: 'EXPENSE',
      }).expect(400);
      expect(message(r2)).toMatch(/POST \/transactions/);
    });

    it('nature TRANSFER is recorded as a transfer between the two locations', async () => {
      const before = await snapshot();
      const m = await postOk('/treasury/deposits', {
        location: 'BANK_1',
        amount: '15',
        nature: 'TRANSFER',
        counterLocation: 'PETTY_CASH',
      });
      expect(m).toMatchObject({
        type: 'TRANSFER',
        fromLocation: 'PETTY_CASH',
        toLocation: 'BANK_1',
      });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '15.000',
        petty: '-15.000',
      });

      await post('/treasury/deposits', {
        location: 'BANK_1',
        amount: '1',
        nature: 'TRANSFER',
      }).expect(400);
      await post('/treasury/transfers', {
        fromLocation: 'BANK_1',
        toLocation: 'BANK_1',
        amount: '1',
      }).expect(400);
    });
  });

  // ─────────────── V14: cash deposit / withdrawal and the activity log ───────────────

  describe('V14: cash deposit and withdrawal (Petty Cash <-> bank), activity log', () => {
    it('deposit = cash into a bank, withdrawal = cash out of a bank; no P&L; refused when short; listed in the activity', async () => {
      await setBalance('PETTY_CASH', '100');
      const before = await snapshot();
      const dep = await postOk('/treasury/deposits', {
        location: 'BANK_2',
        amount: '60',
        nature: 'TRANSFER',
        counterLocation: 'PETTY_CASH',
        description: 'Cash from the info session',
      });
      expect(dep).toMatchObject({ activity: 'CASH_DEPOSIT' });
      const wd = await postOk('/treasury/withdrawals', {
        location: 'BANK_1',
        amount: '25',
        nature: 'TRANSFER',
        counterLocation: 'PETTY_CASH',
      });
      expect(wd).toMatchObject({ activity: 'CASH_WITHDRAWAL' });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '-25.000',
        bank2: '60.000',
        petty: '-35.000', // −60 deposited, +25 withdrawn
      });

      // Petty Cash now holds 65: depositing 66 would make it negative.
      const short = await post('/treasury/deposits', {
        location: 'BANK_1',
        amount: '66',
        nature: 'TRANSFER',
        counterLocation: 'PETTY_CASH',
      }).expect(400);
      expect(message(short)).toMatch(/Insufficient balance in Petty Cash/);

      const activity = (
        await http().get('/treasury/movements?limit=5').set(fm.auth).expect(200)
      ).body as {
        items: { id: string; activity: string; createdBy: { id: string } }[];
        nextCursor: string | null;
      };
      expect(activity.items.slice(0, 2).map((i) => i.id)).toEqual([
        wd.id,
        dep.id,
      ]);
      expect(activity.items[0]).toMatchObject({
        activity: 'CASH_WITHDRAWAL',
        createdBy: { id: vp.id },
      });
      const transfer = await postOk('/treasury/transfers', {
        fromLocation: 'BANK_1',
        toLocation: 'BANK_2',
        amount: '1',
      });
      expect(transfer).toMatchObject({ activity: 'BANK_TRANSFER' });

      // The next page continues where the first stopped.
      const page1 = (
        await http().get('/treasury/movements?limit=1').set(fm.auth).expect(200)
      ).body as { items: { id: string }[]; nextCursor: string };
      const page2 = (
        await http()
          .get(
            `/treasury/movements?limit=1&cursor=${encodeURIComponent(page1.nextCursor)}`,
          )
          .set(fm.auth)
          .expect(200)
      ).body as { items: { id: string }[] };
      expect(page1.items[0].id).toBe(transfer.id);
      expect(page2.items[0].id).toBe(wd.id);
    });
  });

  // ─────────────── Overdraft rule: the same on both paths ───────────────

  describe('no location or member balance may go negative', () => {
    it('treasury path: transfers, withdrawals and advances above the balance are refused', async () => {
      const bank2 = await balance('BANK_2');
      const tooMuch = bank2.plus(1).toFixed(3);
      const expected = `Insufficient balance in Bank Account 2 (book ${bank2.toFixed(3)}, requested ${tooMuch})`;

      const r1 = await post('/treasury/transfers', {
        fromLocation: 'BANK_2',
        toLocation: 'BANK_1',
        amount: tooMuch,
      }).expect(400);
      expect(message(r1)).toBe(expected);
      const r2 = await post('/treasury/withdrawals', {
        location: 'BANK_2',
        amount: tooMuch,
        nature: 'CORRECTION',
        reason: 'x',
      }).expect(400);
      expect(message(r2)).toBe(expected);
      const m = await data.member();
      await post('/treasury/advances', {
        memberId: m.id,
        fromLocation: 'BANK_2',
        amount: tooMuch,
      }).expect(400);
    });

    it('member limits: handover above what is held, advance return above the advance', async () => {
      const m = await data.member('Limited');
      await memberCollects(m.id, '40');
      const r = await post('/treasury/handovers', {
        memberId: m.id,
        toLocation: 'BANK_1',
        amount: '41',
      }).expect(400);
      expect(message(r)).toBe(
        'Insufficient member-held LC funds for Limited (book 40.000, requested 41.000)',
      );
      await post('/treasury/advance-returns', {
        memberId: m.id,
        toLocation: 'BANK_1',
        amount: '1',
      }).expect(400);
    });

    it('transaction-book path: a Done expense above the location balance is refused, nothing saved', async () => {
      await setBalance('PETTY_CASH', '60');
      const supplier = await data.other();
      const eventsBefore = await prisma.financialEvent.count();
      const before = await snapshot();
      const expense = {
        type: 'EXPENSE',
        accountId: acc[OFFICE],
        paymentSource: 'PETTY_CASH',
        payeeId: supplier.id,
      };

      const r = await post('/transactions', {
        ...expense,
        amount: '60.001',
        status: 'DONE',
      }).expect(400);
      expect(message(r)).toBe(
        'Insufficient balance in Petty Cash (book 60.000, requested 60.001)',
      );
      expect(await prisma.financialEvent.count()).toBe(eventsBefore);
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);

      // Draft -> DONE: refused, and the record stays a Draft.
      const draft = await postOk('/transactions', { ...expense, amount: '75' });
      await http()
        .patch(`/transactions/${draft.id as string}`)
        .set(vp.auth)
        .send({ status: 'DONE' })
        .expect(400);
      const stillDraft = await prisma.financialEvent.findUniqueOrThrow({
        where: { id: draft.id as string },
      });
      expect(stillDraft.status).toBe('DRAFT');

      // Exactly the balance is fine: Petty Cash ends at zero.
      await postOk('/transactions', {
        ...expense,
        amount: '60',
        status: 'DONE',
      });
      expect((await balance('PETTY_CASH')).toFixed(3)).toBe('0.000');
      await data.fund(vp, 'PETTY_CASH');
    });

    it('transaction-book path: a refund above the location balance is refused', async () => {
      await setBalance('PETTY_CASH', '10');
      const participant = await data.other();
      await post('/transactions', {
        type: 'INCOME',
        amount: '10.500',
        accountId: acc[IGV_REFUNDS],
        paymentSource: 'PETTY_CASH',
        payerId: participant.id,
        status: 'DONE',
      }).expect(400);
      await data.fund(vp, 'PETTY_CASH');
    });

    it('transaction-book path: member-held and advance expenses cannot exceed the member balance', async () => {
      const m = await data.member('Spender');
      await memberCollects(m.id, '30');
      const supplier = await data.other();
      const expense = {
        type: 'EXPENSE',
        accountId: acc[OFFICE],
        paidByMemberId: m.id,
        payeeId: supplier.id,
        status: 'DONE',
      };

      const r1 = await post('/transactions', {
        ...expense,
        amount: '31',
        paymentSource: 'MEMBER_HELD',
      }).expect(400);
      expect(message(r1)).toBe(
        'Insufficient member-held LC funds for Spender (book 30.000, requested 31.000)',
      );
      const r2 = await post('/transactions', {
        ...expense,
        amount: '1',
        paymentSource: 'MEMBER_ADVANCE',
      }).expect(400);
      expect(message(r2)).toBe(
        'Insufficient open advance for Spender (book 0.000, requested 1.000)',
      );
    });

    it('both paths give the identical error for the same location', async () => {
      const b = await balance('BANK_2');
      const amount = b.plus('0.5').toFixed(3);
      const supplier = await data.other();
      const viaTreasury = await post('/treasury/withdrawals', {
        location: 'BANK_2',
        amount,
        nature: 'CORRECTION',
        reason: 'x',
      }).expect(400);
      const viaBook = await post('/transactions', {
        type: 'EXPENSE',
        amount,
        accountId: acc[OFFICE],
        paymentSource: 'BANK_2',
        payeeId: supplier.id,
        status: 'DONE',
      }).expect(400);
      expect(message(viaBook)).toBe(message(viaTreasury));
    });
  });

  // ─────────────── Reimbursement links ───────────────

  describe('reimbursements link to the original expenses', () => {
    it('supports partial and multi-expense reimbursements, never more than owed', async () => {
      const sara = await data.member('Sara');
      const e1 = await personalExpense(sara.id, '60');
      const e2 = await personalExpense(sara.id, '40');

      const partial = await postOk('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: e1, amount: '25' }],
      });
      expect(partial.amount).toBe('25.000');

      const statement = (
        await http()
          .get(`/treasury/members/${sara.id}/balances`)
          .set(fm.auth)
          .expect(200)
      ).body as {
        owedByLc: string;
        unreimbursedExpenses: {
          transactionId: string;
          remaining: string;
          reimbursed: string;
        }[];
      };
      expect(statement.owedByLc).toBe('75.000');
      expect(statement.unreimbursedExpenses).toEqual([
        expect.objectContaining({
          transactionId: e1,
          reimbursed: '25.000',
          remaining: '35.000',
        }),
        expect.objectContaining({
          transactionId: e2,
          reimbursed: '0.000',
          remaining: '40.000',
        }),
      ]);

      const over = await post('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: e1, amount: '36' }],
      }).expect(400);
      expect(message(over)).toMatch(
        /36\.000 is more than the 35\.000 still owed/,
      );

      const rest = await postOk('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_2',
        expenses: [{ transactionId: e1 }, { transactionId: e2 }],
      });
      expect(rest.amount).toBe('75.000');
      expect((await balance('OWED_TO_MEMBERS', sara.id)).toFixed(3)).toBe(
        '0.000',
      );

      const again = await post('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: e1 }],
      }).expect(400);
      expect(message(again)).toMatch(/already fully reimbursed/);
    });

    it("refuses another member's expense, a bank-paid expense and a Draft", async () => {
      const a = await data.member();
      const b = await data.member();
      const bExpense = await personalExpense(b.id, '10');
      const supplier = await data.other();
      const bankPaid = await postOk('/transactions', {
        type: 'EXPENSE',
        amount: '10',
        accountId: acc[OFFICE],
        paymentSource: 'BANK_1',
        payeeId: supplier.id,
        status: 'DONE',
      });
      const draft = await postOk('/transactions', {
        type: 'EXPENSE',
        amount: '10',
        accountId: acc[OFFICE],
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: a.id,
      });

      const r = await post('/treasury/reimbursements', {
        memberId: a.id,
        fromLocation: 'BANK_1',
        expenses: [
          { transactionId: bExpense },
          { transactionId: bankPaid.id },
          { transactionId: draft.id },
        ],
      }).expect(400);
      const text = message(r);
      expect(text).toMatch(/paid by another member/);
      expect(text).toMatch(/not an expense paid from personal funds/);
      expect(text).toMatch(/only Done expenses can be reimbursed/);
    });

    it('a reimbursed expense cannot be reversed until the reimbursement is reversed', async () => {
      const m = await data.member();
      const expenseId = await personalExpense(m.id, '30');
      const reimbursement = await postOk('/treasury/reimbursements', {
        memberId: m.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: expenseId }],
      });

      const blocked = await post(`/transactions/${expenseId}/reverse`, {
        reason: 'wrong',
      }).expect(409);
      expect(message(blocked)).toMatch(/reverse the reimbursement first/);

      const before = await snapshot(m.id);
      await postOk(
        `/treasury/movements/${reimbursement.id as string}/reverse`,
        { reason: 'Paid twice' },
        vp,
        200,
      );
      expect(delta(before, await snapshot(m.id))).toEqual({
        ...NO_CHANGE,
        bank1: '30.000',
        owed: '30.000',
      });

      await postOk(
        `/transactions/${expenseId}/reverse`,
        { reason: 'wrong' },
        vp,
        200,
      );
      expect((await balance('OWED_TO_MEMBERS', m.id)).toFixed(3)).toBe('0.000');
    });
  });

  // ─────────────── Opening balances ───────────────

  describe('opening balances (VP only, once per location)', () => {
    it('enforces role, uniqueness, and correction by reversal', async () => {
      await post(
        '/treasury/opening-balances',
        { location: 'BANK_1', amount: '10' },
        fm,
      ).expect(403);

      const before = await snapshot();
      const first = await postOk(
        '/treasury/opening-balances',
        { location: 'BANK_1', amount: '10', date: '2026-09-01' },
        vp,
      );
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '10.000',
      });

      const second = await post(
        '/treasury/opening-balances',
        { location: 'BANK_1', amount: '11' },
        vp,
      ).expect(409);
      expect(second.body).toMatchObject({
        statusCode: 409,
        message:
          'This location already has an opening balance; reverse it first to enter a new one',
      });

      await post(
        `/treasury/movements/${first.id as string}/reverse`,
        { reason: 'typo' },
        fm,
      ).expect(403);
      await postOk(
        `/treasury/movements/${first.id as string}/reverse`,
        { reason: 'Typo: should be 12' },
        vp,
        200,
      );
      await postOk(
        '/treasury/opening-balances',
        { location: 'BANK_1', amount: '12', date: '2026-09-01' },
        vp,
      );
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        bank1: '12.000',
      });
    });
  });

  // ─────────────── Reversal ───────────────

  describe('movement reversal', () => {
    it('restores balances once, needs a reason, and is audited', async () => {
      const before = await snapshot();
      const t = await postOk('/treasury/transfers', {
        fromLocation: 'BANK_1',
        toLocation: 'PETTY_CASH',
        amount: '33',
      });

      await post(`/treasury/movements/${t.id as string}/reverse`, {
        reason: '   ',
      }).expect(400);
      const reversed = await postOk(
        `/treasury/movements/${t.id as string}/reverse`,
        { reason: 'Wrong location' },
        vp,
        200,
      );
      expect(reversed.reversed).toBe(true);
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);
      await post(`/treasury/movements/${t.id as string}/reverse`, {
        reason: 'again',
      }).expect(409);

      const detail = (
        await http()
          .get(`/treasury/movements/${t.id as string}`)
          .set(fm.auth)
          .expect(200)
      ).body as {
        journalEntries: { reversalReason: string | null }[];
        auditHistory: { action: string; actor: { id: string } }[];
      };
      expect(detail.journalEntries.map((e) => e.reversalReason)).toEqual([
        null,
        'Wrong location',
      ]);
      expect(detail.auditHistory.map((a) => a.action)).toEqual([
        'treasury.transfer',
        'treasury.movement_reversed',
      ]);
      expect(detail.auditHistory[0].actor.id).toBe(vp.id);
    });

    it('is refused if it would overdraw a location', async () => {
      await setBalance('BANK_2', '0');
      const lender = await data.other();
      const loan = await postOk('/treasury/deposits', {
        location: 'BANK_2', // Petty Cash deposits are refused (VP decision V4)
        amount: '30',
        nature: 'LOAN',
        lenderId: lender.id,
      });
      await postOk('/treasury/transfers', {
        fromLocation: 'BANK_2',
        toLocation: 'BANK_1',
        amount: '30',
      });

      const r = await post(`/treasury/movements/${loan.id as string}/reverse`, {
        reason: 'x',
      }).expect(400);
      expect(message(r)).toBe(
        'Insufficient balance in Bank Account 2 (book 0.000, requested 30.000)',
      );
      await data.fund(vp, 'BANK_2');
    });
  });

  // ─────────────── Balances and history ───────────────

  describe('balances and history', () => {
    it('/balances shows the three locations and, separately, member and control balances', async () => {
      const b = (
        await http().get('/treasury/balances').set(fm.auth).expect(200)
      ).body as {
        locations: Record<Location, string>;
        treasuryTotal: string;
      } & Body;
      expect(b.locations.BANK_1).toBe((await balance('BANK_1')).toFixed(3));
      expect(b.locations.PETTY_CASH).toBe(
        (await balance('PETTY_CASH')).toFixed(3),
      );
      const sum = Object.values(b.locations).reduce(
        (s, v) => s.plus(v),
        new Prisma.Decimal(0),
      );
      expect(b.treasuryTotal).toBe(sum.toFixed(3));
      for (const key of [
        'memberHeldFunds',
        'owedToMembers',
        'memberAdvances',
        'loansPayable',
        'correctionsSuspense',
      ]) {
        expect(b).toHaveProperty(key);
      }
    });

    it('location history: every line incl. transaction book, opening balance before the range, running balance', async () => {
      const day = '2026-09-15';
      const lender = await data.other();
      const supplier = await data.other();
      await postOk('/treasury/deposits', {
        location: 'BANK_2',
        amount: '100',
        nature: 'LOAN',
        lenderId: lender.id,
        date: day,
      });
      await postOk('/treasury/transfers', {
        fromLocation: 'BANK_2',
        toLocation: 'PETTY_CASH',
        amount: '30',
        date: day,
      });
      await postOk('/transactions', {
        type: 'EXPENSE',
        amount: '5',
        date: day,
        accountId: acc[OFFICE],
        paymentSource: 'BANK_2',
        payeeId: supplier.id,
        status: 'DONE',
      });

      const h = (
        await http()
          .get(
            `/treasury/locations/BANK_2/movements?dateFrom=${day}&dateTo=${day}`,
          )
          .set(fm.auth)
          .expect(200)
      ).body as {
        openingBalance: string;
        closingBalance: string;
        items: { change: string; balance: string; sourceType: string }[];
      };
      expect(h.items.map((i) => i.change)).toEqual([
        '100.000',
        '-30.000',
        '-5.000',
      ]);
      expect(h.items.map((i) => i.sourceType)).toEqual([
        'PAYMENT_MOVEMENT',
        'PAYMENT_MOVEMENT',
        'FINANCIAL_EVENT',
      ]);

      let running = new Prisma.Decimal(h.openingBalance);
      for (const item of h.items) {
        running = running.plus(item.change);
        expect(item.balance).toBe(running.toFixed(3));
      }
      expect(h.closingBalance).toBe(running.toFixed(3));
      const asOf = await ledger.accountBalance('BANK_2', {
        to: new Date(`${day}T00:00:00Z`),
      });
      expect(h.closingBalance).toBe(asOf.toFixed(3));

      await http()
        .get('/treasury/locations/SAFE/movements')
        .set(fm.auth)
        .expect(400);

      // Cursor pagination: pages of 2 give the same lines and running balances as one page.
      const base = `/treasury/locations/BANK_2/movements?dateFrom=${day}&dateTo=${day}&limit=2`;
      const first = (await http().get(base).set(fm.auth).expect(200))
        .body as typeof h & { nextCursor: string | null };
      expect(first.items).toHaveLength(2);
      expect(first.nextCursor).toEqual(expect.any(String));
      const second = (
        await http()
          .get(`${base}&cursor=${first.nextCursor}`)
          .set(fm.auth)
          .expect(200)
      ).body as typeof first;
      expect(second.nextCursor).toBeNull();
      expect([...first.items, ...second.items]).toEqual(h.items);
      for (const page of [first, second]) {
        expect(page.openingBalance).toBe(h.openingBalance);
        expect(page.closingBalance).toBe(h.closingBalance);
      }
      await http().get(`${base}&cursor=garbage`).set(fm.auth).expect(400);
    });

    it('reconciliations list: newest first, cursor-paginated', async () => {
      const ids: string[] = [];
      for (const date of ['2026-10-01', '2026-10-02', '2026-10-03']) {
        const r = await postOk('/treasury/reconciliations', {
          location: 'PETTY_CASH',
          countedBalance: '0',
          date,
        });
        ids.push(r.id as string);
      }
      const all = (
        await http()
          .get('/treasury/reconciliations?location=PETTY_CASH&limit=200')
          .set(fm.auth)
          .expect(200)
      ).body as { items: { id: string; date: string }[] };
      const walked: { id: string; date: string }[] = [];
      let cursor: string | null = null;
      do {
        const q = `/treasury/reconciliations?location=PETTY_CASH&limit=2${cursor ? `&cursor=${cursor}` : ''}`;
        const page = (await http().get(q).set(fm.auth).expect(200)).body as {
          items: { id: string; date: string }[];
          nextCursor: string | null;
        };
        walked.push(...page.items);
        cursor = page.nextCursor;
      } while (cursor);
      expect(walked).toEqual(all.items);
      const dates = walked.map((r) => r.date);
      expect(dates).toEqual([...dates].sort().reverse());
      for (const id of ids) expect(walked.map((r) => r.id)).toContain(id);
    });
  });

  // ─────────────── Reconciliation ───────────────

  describe('reconciliation', () => {
    it('a matching count is resolved immediately, with nothing posted', async () => {
      const book = await balance('BANK_1');
      const before = await snapshot();
      const rec = await postOk('/treasury/reconciliations', {
        location: 'BANK_1',
        countedBalance: book.toFixed(3),
      });
      expect(rec).toMatchObject({
        difference: '0.000',
        status: 'RESOLVED_NO_LOSS',
      });
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);
    });

    it('only VP decides; a surplus cannot be booked as a shortage; resolving posts nothing', async () => {
      const book = await balance('PETTY_CASH');
      const shortage = await postOk('/treasury/reconciliations', {
        location: 'PETTY_CASH',
        countedBalance: book.minus(5).toFixed(3),
        explanation: 'Count after the weekend',
      });
      await post(
        `/treasury/reconciliations/${shortage.id as string}/confirm-shortage`,
        { resolution: 'x' },
        fm,
      ).expect(403);

      const before = await snapshot();
      const resolved = await postOk(
        `/treasury/reconciliations/${shortage.id as string}/resolve`,
        { resolution: 'A taxi receipt was found and recorded' },
        vp,
        200,
      );
      expect(resolved.status).toBe('RESOLVED_NO_LOSS');
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);
      await post(
        `/treasury/reconciliations/${shortage.id as string}/confirm-shortage`,
        { resolution: 'x' },
        vp,
      ).expect(409);

      const surplus = await postOk('/treasury/reconciliations', {
        location: 'PETTY_CASH',
        countedBalance: book.plus(10).toFixed(3),
      });
      const r = await post(
        `/treasury/reconciliations/${surplus.id as string}/confirm-shortage`,
        { resolution: 'x' },
        vp,
      ).expect(400);
      expect(message(r)).toMatch(/Only a shortage/);

      const open = (
        await http()
          .get('/treasury/reconciliations?status=UNDER_INVESTIGATION')
          .set(fm.auth)
          .expect(200)
      ).body as { items: { id: string }[]; nextCursor: string | null };
      expect(open.items.map((o) => o.id)).toContain(surplus.id);
    });
  });

  it('requires login', async () => {
    await http().get('/treasury/balances').expect(401);
    await http().post('/treasury/transfers').send({}).expect(401);
  });
});
