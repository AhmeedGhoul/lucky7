import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { JournalSourceType, Prisma, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser, pnlTotals } from './helpers';

/** Frozen "now": Wednesday 2026-11-04, 11:00 in Tunis. */
const NOW = new Date('2026-11-04T10:00:00Z');
const TODAY = '2026-11-04';

const OFFICE = 'LC | Overhead Costs: (Office)';
const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';
const IGV_REFUNDS =
  'LC | Direct Revenue: iGV Refunds & Returns (contra account)';

type Body = Record<string, unknown>;

/**
 * Spec §4 transaction book, checked against every §18 acceptance row about transactions.
 * Balances are compared as before/after deltas, so tests don't depend on each other's data.
 */
describe('Transaction book (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const fixed = (d: Prisma.Decimal) => d.toFixed(3);

  /** POST /transactions as `user` (defaults to the Finance Manager). */
  const create = (body: Body, user: TestUser = vp) =>
    http().post('/transactions').set(user.auth).send(body);
  const patch = (id: string, body: Body, user: TestUser = vp) =>
    http().patch(`/transactions/${id}`).set(user.auth).send(body);

  const createOk = async (body: Body, user: TestUser = vp): Promise<Body> =>
    (await create(body, user).expect(201)).body as Body;

  /** A complete Done income into `paymentSource` (default Bank 1). */
  async function doneIncome(overrides: Body = {}): Promise<Body> {
    const payer = await data.other('Participant');
    return createOk({
      type: 'INCOME',
      amount: '150',
      accountId: acc[IGTA_FEE],
      paymentSource: 'BANK_1',
      payerId: payer.id,
      status: 'DONE',
      ...overrides,
    });
  }

  async function doneExpense(overrides: Body = {}): Promise<Body> {
    const supplier = await data.other('Office supplier');
    return createOk({
      type: 'EXPENSE',
      amount: '100',
      accountId: acc[OFFICE],
      paymentSource: 'BANK_2',
      payeeId: supplier.id,
      status: 'DONE',
      ...overrides,
    });
  }

  /** Snapshot of everything §18 compares: P&L and all balances. */
  async function snapshot(memberId?: string) {
    const pnl = await pnlTotals(app);
    const b = (key: string, personId?: string) =>
      ledger.accountBalance(key, { personId });
    return {
      revenue: pnl.netRevenue,
      expenses: pnl.expenses,
      bank1: await b('BANK_1'),
      bank2: await b('BANK_2'),
      petty: await b('PETTY_CASH'),
      held: memberId
        ? await b('MEMBER_HELD_FUNDS', memberId)
        : new Prisma.Decimal(0),
      owed: memberId
        ? await b('OWED_TO_MEMBERS', memberId)
        : new Prisma.Decimal(0),
      advances: memberId
        ? await b('MEMBER_ADVANCES', memberId)
        : new Prisma.Decimal(0),
    };
  }
  type Snapshot = Awaited<ReturnType<typeof snapshot>>;

  /** before/after difference per key, as "0.000"-style strings. */
  function delta(
    before: Snapshot,
    after: Snapshot,
  ): Record<keyof Snapshot, string> {
    const out = {} as Record<keyof Snapshot, string>;
    for (const k of Object.keys(before) as (keyof Snapshot)[])
      out[k] = fixed(after[k].minus(before[k]));
    return out;
  }
  const NO_CHANGE = {
    revenue: '0.000',
    expenses: '0.000',
    bank1: '0.000',
    bank2: '0.000',
    petty: '0.000',
    held: '0.000',
    owed: '0.000',
    advances: '0.000',
  };

  const entriesFor = (id: string) =>
    prisma.journalEntry.count({
      where: { sourceType: JournalSourceType.FINANCIAL_EVENT, sourceId: id },
    });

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
    // Spending is refused when a location would go negative, so give each one money first.
    for (const location of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const) {
      await data.fund(vp, location);
    }
  });

  afterAll(async () => {
    await app.close();
  });

  // ─────────────── §18 acceptance rows ───────────────

  describe('§18 acceptance', () => {
    it('Create new transaction → defaults to Draft, today’s date and the logged-in responsible user', async () => {
      const tx = await createOk(
        {
          type: 'EXPENSE',
          amount: '12.5',
          accountId: acc[OFFICE],
        },
        fm,
      );
      expect(tx).toMatchObject({
        status: 'DRAFT',
        date: TODAY,
        amount: '12.500',
        responsibleUser: { id: fm.id },
      });
      expect(await entriesFor(tx.id as string)).toBe(0);
    });

    it('VP changes responsible user → allowed; change is audited', async () => {
      const tx = await createOk(
        {
          type: 'EXPENSE',
          amount: '5',
          accountId: acc[OFFICE],
        },
        fm,
      );
      const res = await patch(
        tx.id as string,
        { responsibleUserId: vp.id },
        vp,
      ).expect(200);
      expect((res.body as Body).responsibleUser).toMatchObject({ id: vp.id });

      const row = await prisma.auditLog.findFirstOrThrow({
        where: {
          entityId: tx.id as string,
          action: 'transaction.responsible_user_changed',
        },
      });
      expect(row.actorUserId).toBe(vp.id);
      expect(row.before).toEqual({ responsibleUserId: fm.id });
      expect(row.after).toEqual({ responsibleUserId: vp.id });

      // VP can also assign someone else at creation.
      const assigned = await createOk(
        {
          type: 'EXPENSE',
          amount: '5',
          accountId: acc[OFFICE],
          responsibleUserId: fm.id,
        },
        vp,
      );
      expect(assigned.responsibleUser).toMatchObject({ id: fm.id });
    });

    it('Finance Manager changes responsible user → rejected (403); stays the logged-in user; attempt audited', async () => {
      const tx = await createOk(
        {
          type: 'EXPENSE',
          amount: '5',
          accountId: acc[OFFICE],
        },
        fm,
      );
      await patch(tx.id as string, { responsibleUserId: vp.id }, fm).expect(
        403,
      );

      const unchanged = await prisma.financialEvent.findUniqueOrThrow({
        where: { id: tx.id as string },
      });
      expect(unchanged.responsibleUserId).toBe(fm.id);

      const denied = await prisma.auditLog.findFirstOrThrow({
        where: {
          entityId: tx.id as string,
          action: 'transaction.responsible_user_change_denied',
        },
      });
      expect(denied.actorUserId).toBe(fm.id);
      expect(denied.after).toEqual({ attemptedResponsibleUserId: vp.id });

      // Also on create: nothing is created.
      const before = await prisma.financialEvent.count();
      await create(
        {
          type: 'EXPENSE',
          amount: '5',
          accountId: acc[OFFICE],
          responsibleUserId: vp.id,
        },
        fm,
      ).expect(403);
      expect(await prisma.financialEvent.count()).toBe(before);

      // Naming yourself is fine.
      await create(
        {
          type: 'EXPENSE',
          amount: '5',
          accountId: acc[OFFICE],
          responsibleUserId: fm.id,
        },
        fm,
      ).expect(201);
    });

    it('Income transaction → shows payer and optional member receiver/holder; no expense payee field', async () => {
      const ali = await data.member('Ali');
      const tx = await doneIncome({
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: ali.id,
      });
      expect(tx).toHaveProperty('payer.fullName', 'Participant');
      expect(tx).toHaveProperty('receivedBy.id', ali.id);
      expect(tx).not.toHaveProperty('payee');
      expect(tx).not.toHaveProperty('paidBy');

      const direct = await doneIncome();
      expect(direct.receivedBy).toBeNull(); // the member is optional

      const supplier = await data.other();
      const res = await create({
        type: 'INCOME',
        amount: '1',
        accountId: acc[IGTA_FEE],
        payeeId: supplier.id,
      }).expect(400);
      expect((res.body as { details: string[] }).details.join()).toMatch(
        /income has no payee/i,
      );
    });

    it('Expense transaction → shows supplier/recipient and who paid; supports treasury or Personal Funds', async () => {
      const sara = await data.member('Sara');
      const fromBank = await doneExpense({ paymentSource: 'BANK_1' });
      expect(fromBank).toHaveProperty('payee.fullName', 'Office supplier');
      expect(fromBank.paidBy).toBeNull();
      expect(fromBank).not.toHaveProperty('payer');
      expect(fromBank).not.toHaveProperty('receivedBy');

      const personal = await doneExpense({
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: sara.id,
      });
      expect(personal).toHaveProperty('paidBy.id', sara.id);

      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        payerId: sara.id,
      }).expect(400);
    });

    it('Draft or Pending → no actual P&L, treasury or person balance effect', async () => {
      const ali = await data.member();
      const payer = await data.other();
      const before = await snapshot(ali.id);

      const draft = await createOk({
        type: 'INCOME',
        amount: '999',
        accountId: acc[IGTA_FEE],
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: ali.id,
        payerId: payer.id,
      });
      const pending = await createOk({
        type: 'EXPENSE',
        amount: '888',
        accountId: acc[OFFICE],
        paymentSource: 'BANK_1',
        status: 'PENDING',
      });
      await patch(draft.id as string, { status: 'PENDING' }).expect(200);
      await patch(pending.id as string, {
        status: 'DRAFT',
        amount: '777',
      }).expect(200);

      expect(delta(before, await snapshot(ali.id))).toEqual(NO_CHANGE);
      expect(await entriesFor(draft.id as string)).toBe(0);
      expect(await entriesFor(pending.id as string)).toBe(0);
    });

    it('Pending reminder → posts nothing (the cash-flow forecast does not exist yet; its own test comes with it)', async () => {
      const tx = await createOk({
        type: 'EXPENSE',
        amount: '300',
        accountId: acc[OFFICE],
        status: 'PENDING',
      });
      expect(tx.status).toBe('PENDING');
      expect(await entriesFor(tx.id as string)).toBe(0);
    });

    it('Done income directly to Bank 1 → revenue increases once; Bank 1 increases once', async () => {
      const before = await snapshot();
      const tx = await doneIncome({ amount: '150', paymentSource: 'BANK_1' });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        revenue: '150.000',
        bank1: '150.000',
      });

      // Trying to post it again is refused, and nothing changes.
      await patch(tx.id as string, { status: 'DONE' }).expect(409);
      expect(await entriesFor(tx.id as string)).toBe(1);
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        revenue: '150.000',
        bank1: '150.000',
      });
    });

    it('Done expense from Bank 2 → expense increases once; Bank 2 decreases once', async () => {
      const before = await snapshot();
      await doneExpense({ amount: '100', paymentSource: 'BANK_2' });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        expenses: '100.000',
        bank2: '-100.000',
      });
    });

    it('Done expense from Petty Cash → expense increases once; Petty Cash decreases once', async () => {
      const before = await snapshot();
      await doneExpense({ amount: '42.250', paymentSource: 'PETTY_CASH' });
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        expenses: '42.250',
        petty: '-42.250',
      });
    });

    it('Member pays LC expense personally → P&L expense up; treasury unchanged; amount owed to member up', async () => {
      const sara = await data.member('Sara');
      const before = await snapshot(sara.id);
      await doneExpense({
        amount: '100',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: sara.id,
      });
      expect(delta(before, await snapshot(sara.id))).toEqual({
        ...NO_CHANGE,
        expenses: '100.000',
        owed: '100.000',
      });
    });

    it('Member collects LC income → P&L income up; member-held LC funds up; treasury unchanged', async () => {
      const ali = await data.member('Ali');
      const before = await snapshot(ali.id);
      await doneIncome({
        amount: '150',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: ali.id,
      });
      expect(delta(before, await snapshot(ali.id))).toEqual({
        ...NO_CHANGE,
        revenue: '150.000',
        held: '150.000',
      });
    });

    it('P&L → includes actual received income and paid expenses; excludes reminders and drafts', async () => {
      const before = await snapshot();
      await createOk({
        type: 'INCOME',
        amount: '5000',
        accountId: acc[IGTA_FEE],
      }); // draft
      await createOk({
        type: 'EXPENSE',
        amount: '4000',
        accountId: acc[OFFICE],
        status: 'PENDING',
      });
      await doneIncome({ amount: '10' });
      await doneExpense({ amount: '3' });
      const d = delta(before, await snapshot());
      expect(d.revenue).toBe('10.000');
      expect(d.expenses).toBe('3.000');
    });
  });

  // ─────────────── More rules ───────────────

  describe('validation', () => {
    it('account must match the type', async () => {
      const r1 = await create({
        type: 'INCOME',
        amount: '1',
        accountId: acc[OFFICE],
      }).expect(400);
      expect(JSON.stringify(r1.body)).toMatch(/Income must use/);
      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[IGTA_FEE],
      }).expect(400);
      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc.BANK_1,
      }).expect(400); // cash is not P&L
      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc['LC | Overhead Costs'],
      }).expect(400); // group node
    });

    it('payment source must be allowed for the type', async () => {
      const m = await data.member();
      const r = await create({
        type: 'INCOME',
        amount: '1',
        accountId: acc[IGTA_FEE],
        paymentSource: 'PERSONAL_FUNDS',
        receivedByMemberId: m.id,
      }).expect(400);
      expect(JSON.stringify(r.body)).toMatch(/not allowed for Income/);
    });

    it('member rules: required for member sources, forbidden for treasury, must be an LC member', async () => {
      const supplier = await data.other();
      const m = await data.member();
      const base = {
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        payeeId: supplier.id,
        status: 'DONE',
      };

      await create({ ...base, paymentSource: 'PERSONAL_FUNDS' }).expect(400);
      await create({
        ...base,
        paymentSource: 'BANK_1',
        paidByMemberId: m.id,
      }).expect(400);
      const r = await create({
        ...base,
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: supplier.id,
      }).expect(400);
      expect(JSON.stringify(r.body)).toMatch(/must be an LC member/);
    });

    it('a Done transaction must be complete', async () => {
      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        status: 'DONE',
        paymentSource: 'BANK_1',
      }).expect(400); // no payee
      const supplier = await data.other();
      await create({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        status: 'DONE',
        payeeId: supplier.id,
      }).expect(400); // no source
    });

    it('money must be a positive decimal string with at most 3 decimals', async () => {
      const base = { type: 'EXPENSE', accountId: acc[OFFICE] };
      await create({ ...base, amount: 100 }).expect(400); // a JSON number
      await create({ ...base, amount: '1.0001' }).expect(400);
      await create({ ...base, amount: '-5' }).expect(400);
      await create({ ...base, amount: '0.000' }).expect(400);
      await create({ ...base, amount: '100.001' }).expect(201);
    });

    it('rejects fields the spec forbids (currency, notes, …) and unknown dates', async () => {
      const base = { type: 'EXPENSE', amount: '1', accountId: acc[OFFICE] };
      await create({ ...base, currency: 'EUR' }).expect(400);
      await create({ ...base, notes: 'x' }).expect(400);
      await create({ ...base, date: '2026-02-30' }).expect(400);
      await create({ ...base, status: 'VOIDED' }).expect(400);
    });

    it('the type cannot be changed after creation', async () => {
      const tx = await createOk({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
      });
      await patch(tx.id as string, { type: 'INCOME' }).expect(400);
    });
  });

  describe('Done is final: reverse with a reason', () => {
    it('a Done transaction cannot be edited (409)', async () => {
      const tx = await doneExpense();
      const r = await patch(tx.id as string, { amount: '1' }).expect(409);
      expect((r.body as { message: string }).message).toMatch(
        /reverse it instead/,
      );
    });

    it('reversal cancels the effect exactly once and marks the transaction VOIDED', async () => {
      const before = await snapshot();
      const tx = await doneExpense({
        amount: '70',
        paymentSource: 'PETTY_CASH',
      });

      await http()
        .post(`/transactions/${tx.id as string}/reverse`)
        .set(vp.auth)
        .send({ reason: '  ' })
        .expect(400);
      const res = await http()
        .post(`/transactions/${tx.id as string}/reverse`)
        .set(vp.auth)
        .send({ reason: 'Entered twice by mistake' })
        .expect(200);
      expect((res.body as Body).status).toBe('VOIDED');
      expect(delta(before, await snapshot())).toEqual(NO_CHANGE);

      await http()
        .post(`/transactions/${tx.id as string}/reverse`)
        .set(vp.auth)
        .send({ reason: 'again' })
        .expect(409);
      await patch(tx.id as string, { status: 'DRAFT' }).expect(409);
      expect(await entriesFor(tx.id as string)).toBe(2); // original + reversal

      const detail = (
        await http()
          .get(`/transactions/${tx.id as string}`)
          .set(fm.auth)
          .expect(200)
      ).body as {
        journalEntries: { reversalReason: string | null }[];
        auditHistory: { action: string }[];
      };
      expect(detail.journalEntries[1].reversalReason).toBe(
        'Entered twice by mistake',
      );
      expect(detail.auditHistory.map((a) => a.action)).toEqual([
        'transaction.created',
        'transaction.reversed',
      ]);
    });

    it('only Done transactions can be reversed', async () => {
      const draft = await createOk({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
      });
      await http()
        .post(`/transactions/${draft.id as string}/reverse`)
        .set(vp.auth)
        .send({ reason: 'x' })
        .expect(409);
    });

    it('a Draft completed later posts when it becomes Done', async () => {
      const before = await snapshot();
      const supplier = await data.other();
      const tx = await createOk({
        type: 'EXPENSE',
        amount: '20',
        accountId: acc[OFFICE],
      });
      await patch(tx.id as string, { paymentSource: 'BANK_1' }).expect(200);
      const res = await patch(tx.id as string, {
        payeeId: supplier.id,
        status: 'DONE',
      }).expect(200);
      expect((res.body as Body).status).toBe('DONE');
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        expenses: '20.000',
        bank1: '-20.000',
      });

      const history = await prisma.auditLog.findMany({
        where: { entityType: 'FinancialEvent', entityId: tx.id as string },
        orderBy: { createdAt: 'asc' },
      });
      expect(history.map((h) => h.action)).toEqual([
        'transaction.created',
        'transaction.updated',
        'transaction.status_changed',
      ]);
      expect(history[2].before).toMatchObject({ status: 'DRAFT' });
      expect(history[2].after).toMatchObject({ status: 'DONE' });
    });
  });

  describe('decided posting cases', () => {
    it('refund (Income on a contra-revenue account) reduces net revenue and takes money out', async () => {
      const before = await snapshot();
      const tx = await doneIncome({
        amount: '30',
        accountId: acc[IGV_REFUNDS],
        paymentSource: 'BANK_1',
      });
      expect(tx.isRefund).toBe(true);
      expect(delta(before, await snapshot())).toEqual({
        ...NO_CHANGE,
        revenue: '-30.000',
        bank1: '-30.000',
      });
    });

    it('expense paid from member-held funds reduces what the member holds', async () => {
      const ali = await data.member();
      await doneIncome({
        amount: '150',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: ali.id,
      });
      const before = await snapshot(ali.id);
      await doneExpense({
        amount: '50',
        paymentSource: 'MEMBER_HELD',
        paidByMemberId: ali.id,
      });
      expect(delta(before, await snapshot(ali.id))).toEqual({
        ...NO_CHANGE,
        expenses: '50.000',
        held: '-50.000',
      });
    });

    it('expense paid from an advance reduces the member advance, not member-held funds', async () => {
      const m = await data.member();
      await http()
        .post('/treasury/advances')
        .set(vp.auth)
        .send({ memberId: m.id, fromLocation: 'BANK_1', amount: '100' })
        .expect(201);
      const before = await snapshot(m.id);
      await doneExpense({
        amount: '40',
        paymentSource: 'MEMBER_ADVANCE',
        paidByMemberId: m.id,
      });
      expect(delta(before, await snapshot(m.id))).toEqual({
        ...NO_CHANGE,
        expenses: '40.000',
        advances: '-40.000',
      });
    });
  });

  // ─────────────── List (§4.5) ───────────────

  describe('list', () => {
    /** Each list test uses its own person so results are isolated from other tests. */
    async function seedFor() {
      const person = await data.other(`Person ${randomUUID().slice(0, 8)}`);
      const m = await data.member();
      const mk = (body: Body) =>
        createOk({
          payeeId: person.id,
          type: 'EXPENSE',
          accountId: acc[OFFICE],
          ...body,
        });
      const a = await mk({
        amount: '10',
        date: '2026-10-01',
        paymentSource: 'BANK_1',
        status: 'DONE',
        description: 'Printer paper',
      });
      const b = await mk({
        amount: '30',
        date: '2026-10-01',
        paymentSource: 'PETTY_CASH',
        status: 'DONE',
      });
      const c = await mk({
        amount: '20',
        date: '2026-10-02',
        status: 'PENDING',
        description: 'Planned chairs',
      });
      const d = await createOk({
        type: 'INCOME',
        amount: '100',
        date: '2026-10-02',
        accountId: acc[IGTA_FEE],
        payerId: person.id,
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        status: 'DONE',
      });
      return { person, member: m, ids: { a: a.id, b: b.id, c: c.id, d: d.id } };
    }
    /** Repeated keys for arrays (?status=A&status=B), as a real client would send them. */
    const qs = (query: Record<string, string | string[]>) => {
      const p = new URLSearchParams();
      for (const [k, v] of Object.entries(query))
        for (const x of [v].flat()) p.append(k, x);
      return p.toString();
    };
    const list = async (query: Record<string, string | string[]>) =>
      (
        await http()
          .get(`/transactions?${qs(query)}`)
          .set(fm.auth)
          .expect(200)
      ).body as {
        items: Body[];
        total: number;
        range: { from: string; to: string } | null;
        dailyTotals: {
          date: string;
          income: string;
          expense: string;
          net: string;
        }[];
        totals: { income: string; expense: string; net: string };
        pending: { income: string; expense: string; net: string };
      };

    it('filters by person, date range, type, status, source and proof', async () => {
      const { person, member, ids } = await seedFor();
      const p = { personId: person.id };
      expect((await list(p)).total).toBe(4);
      expect(
        (
          await list({ ...p, dateFrom: '2026-10-02', dateTo: '2026-10-02' })
        ).items
          .map((i) => i.id)
          .sort(),
      ).toEqual([ids.c, ids.d].sort());
      expect(
        (await list({ ...p, type: 'INCOME' })).items.map((i) => i.id),
      ).toEqual([ids.d]);
      expect((await list({ ...p, status: ['DONE'] })).total).toBe(3);
      expect((await list({ ...p, status: ['PENDING', 'DRAFT'] })).total).toBe(
        1,
      );
      expect(
        (await list({ ...p, paymentSource: 'PETTY_CASH' })).items.map(
          (i) => i.id,
        ),
      ).toEqual([ids.b]);
      expect((await list({ ...p, hasProof: 'true' })).total).toBe(0);
      expect((await list({ ...p, hasProof: 'false' })).total).toBe(4);
      expect((await list({ ...p, responsibleUserId: fm.id })).total).toBe(0);
      expect((await list({ ...p, accountId: acc[IGTA_FEE] })).total).toBe(1);
      expect(
        (await list({ personId: member.id })).items.map((i) => i.id),
      ).toEqual([ids.d]); // as member
    });

    it('searches description and person names, case-insensitively', async () => {
      const { person, ids } = await seedFor();
      expect(
        (await list({ personId: person.id, q: 'PRINTER' })).items.map(
          (i) => i.id,
        ),
      ).toEqual([ids.a]);
      expect((await list({ q: person.fullName.toLowerCase() })).total).toBe(4);
    });

    it('sorts by date or amount', async () => {
      const { person } = await seedFor();
      const amounts = async (sort: string, order: string) =>
        (await list({ personId: person.id, sort, order })).items.map(
          (i) => i.amount,
        );
      expect(await amounts('amount', 'asc')).toEqual([
        '10.000',
        '20.000',
        '30.000',
        '100.000',
      ]);
      expect(await amounts('amount', 'desc')).toEqual([
        '100.000',
        '30.000',
        '20.000',
        '10.000',
      ]);
      const dates = (
        await list({ personId: person.id, sort: 'date', order: 'asc' })
      ).items.map((i) => i.date);
      expect(dates).toEqual([...dates].sort());
    });

    it('daily totals count only Done transactions (actual money)', async () => {
      const { person } = await seedFor();
      const res = await list({ personId: person.id });
      expect(res.dailyTotals).toEqual([
        {
          date: '2026-10-01',
          income: '0.000',
          expense: '40.000',
          net: '-40.000',
        },
        // the Pending 20 on Oct 2 is not counted
        {
          date: '2026-10-02',
          income: '100.000',
          expense: '0.000',
          net: '100.000',
        },
      ]);
      expect(res.totals).toEqual({
        income: '100.000',
        expense: '40.000',
        net: '60.000',
      });
      // V12: the Pending 20 is reported on its own, never added to the totals.
      expect(res.pending).toEqual({
        income: '0.000',
        expense: '20.000',
        net: '-20.000',
      });
    });

    it('period presets use Tunis time (frozen clock: Wed 2026-11-04)', async () => {
      expect((await list({ period: 'today' })).range).toEqual({
        from: TODAY,
        to: TODAY,
      });
      expect((await list({ period: 'yesterday' })).range).toEqual({
        from: '2026-11-03',
        to: '2026-11-03',
      });
      expect((await list({ period: 'this_week' })).range).toEqual({
        from: '2026-11-02',
        to: '2026-11-08',
      });
      expect((await list({ period: 'this_month' })).range).toEqual({
        from: '2026-11-01',
        to: '2026-11-30',
      });

      const supplier = await data.other();
      await createOk({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        payeeId: supplier.id,
      }); // today
      await createOk({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        payeeId: supplier.id,
        date: '2026-11-03',
      });
      expect(
        (await list({ period: 'today', personId: supplier.id })).total,
      ).toBe(1);
      expect(
        (await list({ period: 'this_week', personId: supplier.id })).total,
      ).toBe(2);

      await http()
        .get('/transactions')
        .set(fm.auth)
        .query({ period: 'today', dateFrom: TODAY })
        .expect(400);
      await http()
        .get('/transactions')
        .set(fm.auth)
        .query({ dateFrom: '2026-11-05', dateTo: '2026-11-01' })
        .expect(400);
    });

    it('paginates', async () => {
      const { person } = await seedFor();
      const page1 = await list({
        personId: person.id,
        pageSize: '3',
        page: '1',
        sort: 'amount',
        order: 'asc',
      });
      const page2 = await list({
        personId: person.id,
        pageSize: '3',
        page: '2',
        sort: 'amount',
        order: 'asc',
      });
      expect(page1.items).toHaveLength(3);
      expect(page2.items.map((i) => i.amount)).toEqual(['100.000']);
      expect(page2.total).toBe(4);
    });

    it('requires login', async () => {
      await http().get('/transactions').expect(401);
      await http().post('/transactions').send({}).expect(401);
    });
  });

  describe('payment method Bank 1 / Bank 2 / Cash + optional member (VP decision V1)', () => {
    it.each([
      ['INCOME', 'BANK_1', false, 'BANK_1'],
      ['INCOME', 'BANK_2', false, 'BANK_2'],
      ['INCOME', 'CASH', false, 'PETTY_CASH'],
      ['INCOME', 'CASH', true, 'MEMBER_HELD'],
      ['EXPENSE', 'BANK_1', false, 'BANK_1'],
      ['EXPENSE', 'BANK_2', false, 'BANK_2'],
      ['EXPENSE', 'CASH', false, 'PETTY_CASH'],
      ['EXPENSE', 'CASH', true, 'PERSONAL_FUNDS'],
    ] as const)(
      '%s via %s (member: %s) is stored as %s and posts once',
      async (type, method, withMember, source) => {
        const member = withMember ? await data.member() : null;
        const memberField =
          type === 'INCOME' ? 'receivedByMemberId' : 'paidByMemberId';
        const make = type === 'INCOME' ? doneIncome : doneExpense;
        const tx = await make({
          paymentSource: undefined,
          paymentMethod: method,
          ...(member ? { [memberField]: member.id } : {}),
        });
        expect(tx.paymentSource).toBe(source);
        expect(tx.paymentMethod).toBe(method);
        expect(await entriesFor(tx.id as string)).toBe(1);
      },
    );

    it('a bank sent with a member is rejected; both method and source together are rejected', async () => {
      const member = await data.member();
      await create({
        type: 'INCOME',
        amount: '1',
        accountId: acc[IGTA_FEE],
        paymentMethod: 'BANK_1',
        receivedByMemberId: member.id,
      }).expect(400);
      await create({
        type: 'INCOME',
        amount: '1',
        accountId: acc[IGTA_FEE],
        paymentMethod: 'CASH',
        paymentSource: 'PETTY_CASH',
      }).expect(400);
    });

    it('a Draft may have a member and no method; choosing a bank later clears the member', async () => {
      const member = await data.member();
      const draft = await createOk({
        type: 'EXPENSE',
        amount: '5',
        accountId: acc[OFFICE],
        paidByMemberId: member.id,
      });
      expect(draft.paymentSource).toBeNull();
      const updated = (
        await patch(draft.id as string, { paymentMethod: 'BANK_1' }).expect(200)
      ).body as Body;
      expect(updated.paymentSource).toBe('BANK_1');
      expect(updated.paidBy).toBeNull();
    });

    it('a Done record needs a method', async () => {
      const supplier = await data.other('Supplier');
      await create({
        type: 'EXPENSE',
        amount: '5',
        accountId: acc[OFFICE],
        payeeId: supplier.id,
        status: 'DONE',
      }).expect(400);
    });

    it('old MEMBER_HELD expense and MEMBER_ADVANCE records still show as Cash and can be reversed', async () => {
      const member = await data.member();
      // Give the member LC money to spend (held funds) and an advance.
      await doneIncome({
        amount: '50',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: member.id,
      });
      await http()
        .post('/treasury/advances')
        .set(vp.auth)
        .send({ memberId: member.id, fromLocation: 'BANK_1', amount: '30' })
        .expect(201);
      const before = await snapshot(member.id);
      for (const [source, amount] of [
        ['MEMBER_HELD', '20'],
        ['MEMBER_ADVANCE', '10'],
      ]) {
        const tx = await doneExpense({
          amount,
          paymentSource: source,
          paidByMemberId: member.id,
        });
        expect(tx.paymentSource).toBe(source);
        expect(tx.paymentMethod).toBe('CASH');
        await http()
          .post(`/transactions/${tx.id as string}/reverse`)
          .set(vp.auth)
          .send({ reason: 'Old record corrected' })
          .expect(200);
        expect(await entriesFor(tx.id as string)).toBe(2);
      }
      expect(delta(before, await snapshot(member.id))).toEqual(NO_CHANGE);
    });
  });
});
