import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-12-31T10:00:00Z');
const OFFICE = 'LC | Overhead Costs: (Office)';
const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';

type Body = Record<string, unknown>;

interface Statement {
  person: Body;
  paidToLc: { total: string; payments: string; loansGiven: string };
  receivedFromLc: {
    total: string;
    asPayee: string;
    refunds: string;
    reimbursements: string;
    advances: string;
    loanRepayments: string;
  };
  paidPersonally: string;
  spentForLc: { fromHeldFunds: string; fromAdvance: string };
  collectedForLc: string;
  handedOver: string;
  advancesReturned: string;
  memberHeldFunds: string;
  advancesOutstanding: string;
  owedToLc: {
    total: string;
    memberHeldFunds: string;
    advancesOutstanding: string;
  };
  owedByLc: { total: string; personalExpenses: string; loans: string };
  items: {
    unsettled: {
      status?: string;
      kind?: string;
      remaining?: string;
      amount: string;
      transactionId?: string;
    }[];
    settled: {
      status: string;
      transactionId: string;
      reimbursements: unknown[];
    }[];
  };
  history: {
    kind: string;
    role: string;
    category: string | null;
    isReversal: boolean;
    sourceType: string;
    hasProof: boolean;
    effect: Record<string, string>;
  }[];
}

/** Spec §5: People API and the person financial statement, checked with the §3.3 examples. */
describe('People & statements (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;

  const http = () => request(app.getHttpServer());
  const post = (path: string, body: Body) =>
    http().post(path).set(vp.auth).send(body);
  const postOk = async (path: string, body: Body, status = 201) =>
    (await post(path, body).expect(status)).body as Body;
  const statement = async (id: string, query = '') =>
    (
      await http()
        .get(`/people/${id}/statement${query}`)
        .set(vp.auth)
        .expect(200)
    ).body as Statement;
  const newPerson = async (
    type: 'LC_MEMBER' | 'OTHER',
    fullName = `P ${randomUUID().slice(0, 6)}`,
  ) =>
    (await postOk('/people', { type, fullName })) as {
      id: string;
      fullName: string;
    };

  async function expense(body: Body) {
    return postOk('/transactions', {
      type: 'EXPENSE',
      accountId: acc[OFFICE],
      status: 'DONE',
      ...body,
    });
  }
  async function income(body: Body) {
    return postOk('/transactions', {
      type: 'INCOME',
      accountId: acc[IGTA_FEE],
      status: 'DONE',
      ...body,
    });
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
    // Acts as VP Finance: a Finance Manager's money actions would wait for approval (V17).
    vp = await data.user(Role.VP_FINANCE);
    for (const l of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
      await data.fund(vp, l);
  });

  afterAll(async () => {
    await app.close();
  });

  // ─────────────── §3.3 examples through the statement ───────────────

  describe('spec §3.3 examples', () => {
    it('member pays 100 personally, then the LC reimburses from Bank 1', async () => {
      const sara = await newPerson('LC_MEMBER', 'Sara');
      const supplier = await newPerson('OTHER', 'Office supplier');
      const e = await expense({
        amount: '100',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: sara.id,
        payeeId: supplier.id,
      });

      let s = await statement(sara.id);
      expect(s.paidPersonally).toBe('100.000');
      expect(s.owedByLc).toEqual({
        total: '100.000',
        personalExpenses: '100.000',
        loans: '0.000',
      });
      expect(s.owedToLc.total).toBe('0.000');
      expect(s.items.unsettled).toEqual([
        expect.objectContaining({
          transactionId: e.id,
          status: 'UNSETTLED',
          remaining: '100.000',
        }),
      ]);
      expect((await statement(supplier.id)).receivedFromLc).toMatchObject({
        total: '100.000',
        asPayee: '100.000',
      });

      await postOk('/treasury/reimbursements', {
        memberId: sara.id,
        fromLocation: 'BANK_1',
        expenses: [{ transactionId: e.id }],
      });

      s = await statement(sara.id);
      expect(s.paidPersonally).toBe('100.000'); // still 100, not 200: no second expense
      expect(s.owedByLc.total).toBe('0.000');
      expect(s.receivedFromLc).toMatchObject({
        total: '100.000',
        reimbursements: '100.000',
      });
      expect(s.items.unsettled).toEqual([]);
      expect(s.items.settled).toEqual([
        expect.objectContaining({
          transactionId: e.id,
          status: 'SETTLED',
          reimbursements: [expect.anything()],
        }),
      ]);
      expect(
        s.history.map((h) => [
          h.kind,
          h.role,
          h.effect.owedForPersonalExpenses,
        ]),
      ).toEqual([
        ['PAID_PERSONALLY', 'MEMBER', '100.000'],
        ['REIMBURSED', 'MEMBER', '-100.000'],
      ]);
      expect(s.history[0].category).toBe(OFFICE);
    });

    it('member receives 150 from a participant, then hands it over to Petty Cash', async () => {
      const ali = await newPerson('LC_MEMBER', 'Ali');
      const participant = await newPerson('OTHER', 'Participant');
      await income({
        amount: '150',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: ali.id,
        payerId: participant.id,
      });

      let s = await statement(ali.id);
      expect(s.collectedForLc).toBe('150.000');
      expect(s.memberHeldFunds).toBe('150.000');
      expect(s.owedToLc).toEqual({
        total: '150.000',
        memberHeldFunds: '150.000',
        advancesOutstanding: '0.000',
      });
      expect(s.items.unsettled).toEqual([
        expect.objectContaining({
          kind: 'MEMBER_HELD_FUNDS',
          amount: '150.000',
        }),
      ]);
      const participantBefore = await statement(participant.id);
      expect(participantBefore.paidToLc).toEqual({
        total: '150.000',
        payments: '150.000',
        loansGiven: '0.000',
      });

      await postOk('/treasury/handovers', {
        memberId: ali.id,
        toLocation: 'PETTY_CASH',
        amount: '150',
      });

      s = await statement(ali.id);
      expect(s.memberHeldFunds).toBe('0.000');
      expect(s.owedToLc.total).toBe('0.000');
      expect(s.handedOver).toBe('150.000');
      expect(s.collectedForLc).toBe('150.000'); // no second income
      expect(await statement(participant.id)).toEqual(participantBefore);
      expect(s.history.map((h) => h.kind)).toEqual([
        'COLLECTED_FOR_LC',
        'HANDED_OVER',
      ]);
    });

    it('a transfer Bank 1 → Bank 2 changes nobody’s statement', async () => {
      const sara = await newPerson('LC_MEMBER');
      const supplier = await newPerson('OTHER');
      await expense({
        amount: '40',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: sara.id,
        payeeId: supplier.id,
      });
      const before = [await statement(sara.id), await statement(supplier.id)];

      await postOk('/treasury/transfers', {
        fromLocation: 'BANK_1',
        toLocation: 'BANK_2',
        amount: '200',
      });
      expect([await statement(sara.id), await statement(supplier.id)]).toEqual(
        before,
      );
    });

    it('advance 200, spend 120 from it, return 80', async () => {
      const m = await newPerson('LC_MEMBER');
      const supplier = await newPerson('OTHER');
      await postOk('/treasury/advances', {
        memberId: m.id,
        fromLocation: 'PETTY_CASH',
        amount: '200',
      });
      expect((await statement(m.id)).advancesOutstanding).toBe('200.000');

      await expense({
        amount: '120',
        paymentSource: 'MEMBER_ADVANCE',
        paidByMemberId: m.id,
        payeeId: supplier.id,
      });
      expect((await statement(m.id)).advancesOutstanding).toBe('80.000');

      await postOk('/treasury/advance-returns', {
        memberId: m.id,
        toLocation: 'BANK_1',
        amount: '80',
      });
      const s = await statement(m.id);
      expect(s.advancesOutstanding).toBe('0.000');
      expect(s.receivedFromLc.advances).toBe('200.000');
      expect(s.spentForLc.fromAdvance).toBe('120.000');
      expect(s.advancesReturned).toBe('80.000');
      expect(s.paidPersonally).toBe('0.000'); // spending an advance is not paying personally
      expect(
        s.history.map((h) => [h.kind, h.effect.advancesOutstanding]),
      ).toEqual([
        ['ADVANCE_RECEIVED', '200.000'],
        ['SPENT_FROM_ADVANCE', '-120.000'],
        ['ADVANCE_RETURNED', '-80.000'],
      ]);
    });
  });

  // ─────────────── Statement rules ───────────────

  describe('statement rules', () => {
    it('owed to and owed by the LC are separate, never netted', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await expense({
        amount: '50',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: m.id,
        payeeId: other.id,
      });
      await income({
        amount: '30',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });

      const s = await statement(m.id);
      expect(s.owedByLc.total).toBe('50.000');
      expect(s.owedToLc.total).toBe('30.000');
      expect(JSON.stringify(s)).not.toMatch(/"net/i);
    });

    it('balances equal the journal for that person', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await income({
        amount: '75',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });
      const s = await statement(m.id);
      expect(s.memberHeldFunds).toBe(
        (
          await ledger.accountBalance('MEMBER_HELD_FUNDS', { personId: m.id })
        ).toFixed(3),
      );
    });

    it('a reversed expense leaves flows, items and balances; history shows both entries', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      const e = await expense({
        amount: '25',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: m.id,
        payeeId: other.id,
      });
      await postOk(
        `/transactions/${e.id as string}/reverse`,
        { reason: 'Duplicate' },
        200,
      );

      const s = await statement(m.id);
      expect(s.paidPersonally).toBe('0.000');
      expect(s.owedByLc.total).toBe('0.000');
      expect(s.items).toEqual({ unsettled: [], settled: [] });
      expect(
        s.history.map((h) => [
          h.kind,
          h.isReversal,
          h.effect.owedForPersonalExpenses,
        ]),
      ).toEqual([
        ['PAID_PERSONALLY', false, '25.000'],
        ['PAID_PERSONALLY', true, '-25.000'],
      ]);
    });

    it('the period filters flows and history; balances are as of dateTo', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await income({
        amount: '10',
        date: '2026-10-01',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });
      await income({
        amount: '20',
        date: '2026-10-20',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });

      const oct1 = await statement(
        m.id,
        '?dateFrom=2026-10-01&dateTo=2026-10-10',
      );
      expect(oct1.collectedForLc).toBe('10.000');
      expect(oct1.history).toHaveLength(1);
      expect(oct1.memberHeldFunds).toBe('10.000');

      const late = await statement(m.id, '?dateFrom=2026-10-15');
      expect(late.collectedForLc).toBe('20.000');
      expect(late.memberHeldFunds).toBe('30.000'); // balance as of today, includes the earlier 10
    });

    it('a lender sees the loan given and repaid', async () => {
      const lender = await newPerson('OTHER', 'Alumni');
      await postOk('/treasury/deposits', {
        location: 'BANK_2',
        amount: '500',
        nature: 'LOAN',
        lenderId: lender.id,
      });
      await postOk('/treasury/withdrawals', {
        location: 'BANK_2',
        amount: '200',
        nature: 'LOAN',
        lenderId: lender.id,
      });
      const s = await statement(lender.id);
      expect(s.paidToLc).toEqual({
        total: '500.000',
        payments: '0.000',
        loansGiven: '500.000',
      });
      expect(s.receivedFromLc.loanRepayments).toBe('200.000');
      expect(s.owedByLc).toEqual({
        total: '300.000',
        personalExpenses: '0.000',
        loans: '300.000',
      });
      expect(s.history.map((h) => [h.kind, h.role])).toEqual([
        ['LOAN_GIVEN', 'LENDER'],
        ['LOAN_REPAID', 'LENDER'],
      ]);
    });

    it('the treasury member-balances endpoint shows the same numbers', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await expense({
        amount: '12',
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: m.id,
        payeeId: other.id,
      });
      await income({
        amount: '7',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });

      const s = await statement(m.id);
      const t = (
        await http()
          .get(`/treasury/members/${m.id}/balances`)
          .set(vp.auth)
          .expect(200)
      ).body as Body;
      expect(t).toMatchObject({
        memberHeldFunds: s.memberHeldFunds,
        owedByLc: s.owedByLc.personalExpenses,
        openAdvance: s.advancesOutstanding,
      });
    });
  });

  // ─────────────── No balance can be set by hand ───────────────

  describe('no endpoint may set a balance', () => {
    it('balance-like fields are rejected on create and update', async () => {
      for (const field of [
        'memberHeldFunds',
        'balance',
        'owedByLc',
        'advancesOutstanding',
      ]) {
        await post('/people', {
          type: 'LC_MEMBER',
          fullName: 'X',
          [field]: '100',
        }).expect(400);
      }
      const p = await newPerson('LC_MEMBER');
      await http()
        .patch(`/people/${p.id}`)
        .set(vp.auth)
        .send({ owedToLc: '5' })
        .expect(400);
      expect((await statement(p.id)).owedToLc.total).toBe('0.000');
    });

    it('the statement is read-only', async () => {
      const p = await newPerson('OTHER');
      await http()
        .patch(`/people/${p.id}/statement`)
        .set(vp.auth)
        .send({ paidToLc: '1' })
        .expect(404);
      await http()
        .put(`/people/${p.id}/statement`)
        .set(vp.auth)
        .send({})
        .expect(404);
      await http()
        .post(`/people/${p.id}/statement`)
        .set(vp.auth)
        .send({})
        .expect(404);
    });
  });

  // ─────────────── CRUD, search, rules ───────────────

  describe('people CRUD', () => {
    it('tabs, search and pagination', async () => {
      const tag = randomUUID().slice(0, 8);
      await postOk('/people', {
        type: 'LC_MEMBER',
        fullName: `Amira ${tag}`,
        email: `amira.${tag}@lc.tn`,
      });
      await postOk('/people', {
        type: 'LC_MEMBER',
        fullName: `Bilel ${tag}`,
        phone: `+216 ${tag}`,
      });
      await postOk('/people', { type: 'OTHER', fullName: `Hotel ${tag}` });

      const list = async (q: string) =>
        (await http().get(`/people?${q}`).set(vp.auth).expect(200)).body as {
          items: Body[];
          total: number;
        };
      const members = await list(`type=LC_MEMBER&q=${tag}`);
      expect(members.items.map((p) => p.fullName)).toEqual([
        `Amira ${tag}`,
        `Bilel ${tag}`,
      ]);
      expect(
        (await list(`type=OTHER&q=${tag}`)).items.map((p) => p.fullName),
      ).toEqual([`Hotel ${tag}`]);
      expect((await list(`q=AMIRA.${tag.toUpperCase()}`)).total).toBe(1); // email, case-insensitive
      expect((await list(`q=${encodeURIComponent(`+216 ${tag}`)}`)).total).toBe(
        1,
      ); // phone
      const page2 = await list(`q=${tag}&pageSize=2&page=2`);
      expect(page2.items).toHaveLength(1);
      expect(page2.total).toBe(3);
    });

    it('get shows the profile with headline balances; update is audited', async () => {
      const p = await newPerson('LC_MEMBER', 'Before');
      await http()
        .patch(`/people/${p.id}`)
        .set(vp.auth)
        .send({ fullName: 'After', email: 'after@lc.tn' })
        .expect(200);
      const got = (await http().get(`/people/${p.id}`).set(vp.auth).expect(200))
        .body as Body;
      expect(got).toMatchObject({
        fullName: 'After',
        summary: { memberHeldFunds: '0.000' },
      });

      const audit = await prisma.auditLog.findFirstOrThrow({
        where: { entityId: p.id, action: 'person.updated' },
      });
      expect(audit.actorUserId).toBe(vp.id);
      expect(audit.before).toMatchObject({ fullName: 'Before' });
      expect(audit.after).toMatchObject({
        fullName: 'After',
        email: 'after@lc.tn',
      });
    });

    it('delete only works for a person never used', async () => {
      const unused = await newPerson('OTHER');
      await http().delete(`/people/${unused.id}`).set(vp.auth).expect(204);
      await http().get(`/people/${unused.id}`).set(vp.auth).expect(404);

      const used = await newPerson('OTHER');
      await income({ amount: '1', paymentSource: 'BANK_1', payerId: used.id });
      const r = await http()
        .delete(`/people/${used.id}`)
        .set(vp.auth)
        .expect(409);
      expect((r.body as { message: string }).message).toMatch(
        /deactivate them instead/,
      );
    });

    it('cannot deactivate with open balances; inactive people cannot be used in new records', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await income({
        amount: '9',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });

      const r = await http()
        .patch(`/people/${m.id}`)
        .set(vp.auth)
        .send({ isActive: false })
        .expect(409);
      expect((r.body as { message: string }).message).toMatch(
        /member-held LC funds 9\.000/,
      );

      await postOk('/treasury/handovers', {
        memberId: m.id,
        toLocation: 'BANK_1',
        amount: '9',
      });
      await http()
        .patch(`/people/${m.id}`)
        .set(vp.auth)
        .send({ isActive: false })
        .expect(200);
      const tx = await post('/transactions', {
        type: 'INCOME',
        amount: '1',
        accountId: acc[IGTA_FEE],
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
        status: 'DONE',
      }).expect(400);
      expect(JSON.stringify(tx.body)).toMatch(/inactive/);
      await post('/treasury/advances', {
        memberId: m.id,
        fromLocation: 'BANK_1',
        amount: '1',
      }).expect(400);
    });

    it('an LC member used as a member cannot become an Other person', async () => {
      const m = await newPerson('LC_MEMBER');
      const other = await newPerson('OTHER');
      await income({
        amount: '3',
        paymentSource: 'MEMBER_HELD',
        receivedByMemberId: m.id,
        payerId: other.id,
      });
      await http()
        .patch(`/people/${m.id}`)
        .set(vp.auth)
        .send({ type: 'OTHER' })
        .expect(409);

      const fresh = await newPerson('LC_MEMBER');
      await http()
        .patch(`/people/${fresh.id}`)
        .set(vp.auth)
        .send({ type: 'OTHER' })
        .expect(200);
    });

    it('requires login', async () => {
      await http().get('/people').expect(401);
    });
  });
});
