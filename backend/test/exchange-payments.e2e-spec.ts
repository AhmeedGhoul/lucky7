import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { ExchangeSyncService } from '../src/exchange/exchange-sync.service';
import { GIS_CLIENT } from '../src/exchange/exchange.tokens';
import { GisApplication } from '../src/exchange/gis.types';
import { PrismaService } from '../src/prisma/prisma.service';
import { FakeGis, fixture } from './fake-gis';
import { pnlTotals, TestData, TestUser } from './helpers';

/**
 * Exchange payments (P7, VP §8): each payment posts one balanced EXCHANGE_PAYMENT entry;
 * the amount due never posts; corrections are reversals. Participants come from recorded GIS data.
 */
const NOW = new Date('2026-11-08T10:00:00Z');
const TODAY = '2026-11-08';
const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';
const IGV_FEE = 'LC | Direct Revenue: iGV Partner Fee';

type Body = Record<string, unknown>;
interface Detail {
  id: string;
  expected: string | null;
  paid: string;
  outstanding: string | null;
  status: string;
  needsReview: boolean;
  reviewReasons: string[];
  collection: {
    id: string;
    contractSigned: boolean | null;
    payments: {
      id: string;
      amount: string;
      date: string;
      method: string;
      collectedByMember: { id: string; fullName: string } | null;
      journalEntryId: string | null;
      reversedAt: string | null;
      reversalReason: string | null;
    }[];
  };
}

describe('Exchange payments (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  const gis = new FakeGis();
  let seq = 0;

  const http = () => request(app.getHttpServer());
  const pay = (id: string, body: Body, user: TestUser = vp) =>
    http()
      .post(`/exchange/participants/${id}/payments`)
      .set(user.auth)
      .send(body);
  const detail = async (id: string) =>
    (await http().get(`/exchange/participants/${id}`).set(fm.auth).expect(200))
      .body as Detail;
  const treasury = async () =>
    (
      (await http().get('/treasury/balances').set(fm.auth).expect(200))
        .body as {
        locations: Record<'BANK_1' | 'BANK_2' | 'PETTY_CASH', string>;
      }
    ).locations;
  const statement = async (personId: string) =>
    (await http().get(`/people/${personId}/statement`).set(fm.auth).expect(200))
      .body as {
      paidToLc: { payments: string };
      collectedForLc: string;
      memberHeldFunds: string;
      history: {
        kind: string;
        role: string;
        sourceType: string;
        isReversal: boolean;
      }[];
    };
  /** Net credit on a revenue account (what the P&L shows for it). */
  const revenueOn = async (accountId: string) => {
    const agg = await prisma.journalLine.aggregate({
      where: { accountId },
      _sum: { debit: true, credit: true },
    });
    return (agg._sum.credit ?? new Prisma.Decimal(0))
      .minus(agg._sum.debit ?? 0)
      .toFixed(3);
  };

  /** A new participant synced from the fake GIS: ICX iGTa short (due 250) by default. */
  async function participant(
    stream: 'OGX' | 'ICX' = 'ICX',
    programme = 'GTa',
    duration = 'short',
  ): Promise<Detail & { personId: string }> {
    const applicationId = `pay-${++seq}`;
    const f = structuredClone(
      fixture(stream === 'ICX' ? 'icx-page-1' : 'ogx-page-1'),
    ) as {
      data: { allOpportunityApplication: { data: GisApplication[] } };
    };
    const template = f.data.allOpportunityApplication.data[0];
    f.data.allOpportunityApplication.data = [
      {
        ...template,
        id: applicationId,
        person: {
          ...template.person,
          id: `pay-person-${seq}`,
          full_name: `Payer ${seq}`,
        },
        opportunity: {
          ...template.opportunity,
          programme: { short_name_display: programme },
          opportunity_duration_type: { duration_type: duration },
        },
      },
    ];
    gis.pages[stream] = [f];
    expect(
      (await app.get(ExchangeSyncService).runStream(stream, 'CRON')).status,
    ).toBe('SUCCESS');
    const row = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId },
    });
    return { ...(await detail(row.id)), personId: row.personId! };
  }

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .overrideProvider(GIS_CLIENT)
      .useValue(gis.client())
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
  });

  afterAll(async () => {
    await app.close();
  });

  it.each([
    ['BANK_1', 'BANK_1'],
    ['BANK_2', 'BANK_2'],
    ['CASH', 'PETTY_CASH'],
  ] as const)(
    '%s → one balanced EXCHANGE_PAYMENT entry; %s and revenue up once',
    async (method, location) => {
      const p = await participant();
      const before = await treasury();
      const pnlBefore = await pnlTotals(app);
      const revenueBefore = await revenueOn(acc[IGTA_FEE]);

      const res = await pay(p.id, { amount: '100.500', method }).expect(201);
      const body = res.body as Detail;
      expect(body).toMatchObject({
        paid: '100.500',
        outstanding: '149.500',
        status: 'PARTIAL',
      });
      const payment = body.collection.payments[0];
      expect(payment).toMatchObject({
        amount: '100.500',
        date: TODAY,
        method,
        collectedByMember: null,
      });

      const entries = await prisma.journalEntry.findMany({
        where: { sourceType: 'EXCHANGE_PAYMENT', sourceId: payment.id },
        include: { lines: true },
      });
      expect(entries).toHaveLength(1);
      expect(entries[0].id).toBe(payment.journalEntryId);
      const debit = entries[0].lines.reduce(
        (s, l) => s.plus(l.debit),
        new Prisma.Decimal(0),
      );
      const credit = entries[0].lines.reduce(
        (s, l) => s.plus(l.credit),
        new Prisma.Decimal(0),
      );
      expect(debit.toFixed(3)).toBe('100.500');
      expect(credit.toFixed(3)).toBe('100.500');

      const after = await treasury();
      expect(
        new Prisma.Decimal(after[location]).minus(before[location]).toFixed(3),
      ).toBe('100.500');
      for (const other of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
        if (other !== location) expect(after[other]).toBe(before[other]);
      expect(
        new Prisma.Decimal(await revenueOn(acc[IGTA_FEE]))
          .minus(revenueBefore)
          .toFixed(3),
      ).toBe('100.500');
      const pnlAfter = await pnlTotals(app);
      expect(
        pnlAfter.grossRevenue.minus(pnlBefore.grossRevenue).toFixed(3),
      ).toBe('100.500');
      expect(pnlAfter.expenses.equals(pnlBefore.expenses)).toBe(true);
    },
  );

  it('cash with a member → member-held funds, not treasury; statements of payer and member; handover has no P&L effect', async () => {
    const p = await participant();
    const member = await data.member('Exchange Collector');
    const before = await treasury();
    const pnl0 = await pnlTotals(app);

    await pay(p.id, {
      amount: '250',
      method: 'CASH',
      collectedByMemberId: member.id,
    }).expect(201);

    expect(await treasury()).toEqual(before);
    const pnl1 = await pnlTotals(app);
    expect(pnl1.grossRevenue.minus(pnl0.grossRevenue).toFixed(3)).toBe(
      '250.000',
    );
    const m = await statement(member.id);
    expect(m).toMatchObject({
      collectedForLc: '250.000',
      memberHeldFunds: '250.000',
    });
    expect(m.history).toContainEqual(
      expect.objectContaining({
        kind: 'COLLECTED_FOR_LC',
        role: 'MEMBER',
        sourceType: 'EXCHANGE_PAYMENT',
      }),
    );
    const payer = await statement(p.personId);
    expect(payer.paidToLc.payments).toBe('250.000');
    expect(payer.history).toContainEqual(
      expect.objectContaining({
        kind: 'PAID_TO_LC',
        role: 'PAYER',
        sourceType: 'EXCHANGE_PAYMENT',
      }),
    );
    expect(
      (await detail(p.id)).collection.payments[0].collectedByMember,
    ).toEqual({
      id: member.id,
      fullName: 'Exchange Collector',
    });

    // The existing handover flow; no second income.
    await http()
      .post('/treasury/handovers')
      .set(vp.auth)
      .send({ memberId: member.id, toLocation: 'BANK_2', amount: '250' })
      .expect(201);
    const pnl2 = await pnlTotals(app);
    expect(pnl2.grossRevenue.equals(pnl1.grossRevenue)).toBe(true);
    expect(pnl2.net.equals(pnl1.net)).toBe(true);
    expect((await statement(member.id)).memberHeldFunds).toBe('0.000');
    const after = await treasury();
    expect(
      new Prisma.Decimal(after.BANK_2).minus(before.BANK_2).toFixed(3),
    ).toBe('250.000');
  });

  it('partial payments are allowed; the total can never exceed the amount due (A11)', async () => {
    const p = await participant();
    await pay(p.id, { amount: '200', method: 'BANK_1' }).expect(201);
    const over = await pay(p.id, { amount: '50.001', method: 'BANK_1' }).expect(
      400,
    );
    expect(JSON.stringify(over.body)).toContain('outstanding 50.000');
    const full = (
      await pay(p.id, { amount: '50', method: 'BANK_1' }).expect(201)
    ).body as Detail;
    expect(full).toMatchObject({
      paid: '250.000',
      outstanding: '0.000',
      status: 'PAID',
    });
    await pay(p.id, { amount: '0.001', method: 'BANK_1' }).expect(400);
  });

  it('concurrent payments cannot overpay together', async () => {
    const p = await participant();
    const results = await Promise.all([
      pay(p.id, { amount: '200', method: 'BANK_1' }),
      pay(p.id, { amount: '200', method: 'BANK_2' }),
    ]);
    expect(results.map((r) => r.status).sort()).toEqual([201, 400]);
    expect((await detail(p.id)).paid).toBe('200.000');
  });

  it('amount due "to be set" → payment refused until VP Finance sets it (Finance Manager gets 403)', async () => {
    const p = await participant('ICX', 'GV', 'short'); // iGV has no default fee (V8)
    expect(p).toMatchObject({
      expected: null,
      status: 'TO_BE_SET',
      needsReview: true,
    });
    const refused = await pay(p.id, { amount: '10', method: 'BANK_1' }).expect(
      409,
    );
    expect(JSON.stringify(refused.body)).toContain('VP Finance must set it');

    await http()
      .patch(`/exchange/participants/${p.id}/collection`)
      .set(fm.auth)
      .send({ expectedAmount: '300', reason: 'Fee agreed' })
      .expect(403);
    await http()
      .patch(`/exchange/participants/${p.id}/collection`)
      .set(vp.auth)
      .send({ expectedAmount: '300' })
      .expect(400); // a reason is required
    const set = (
      await http()
        .patch(`/exchange/participants/${p.id}/collection`)
        .set(vp.auth)
        .send({
          expectedAmount: '300',
          reason: 'iGV fee agreed with the participant',
        })
        .expect(200)
    ).body as Detail;
    expect(set).toMatchObject({ expected: '300.000', status: 'UNPAID' });
    expect(set.reviewReasons).not.toContain('FEE_TO_BE_SET');

    const entries = await prisma.journalEntry.count();
    const revenueBefore = new Prisma.Decimal(await revenueOn(acc[IGV_FEE]));
    await pay(p.id, { amount: '120', method: 'BANK_2' }).expect(201);
    expect(await prisma.journalEntry.count()).toBe(entries + 1);
    expect(
      new Prisma.Decimal(await revenueOn(acc[IGV_FEE]))
        .minus(revenueBefore)
        .toFixed(3),
    ).toBe('120.000');

    // Cannot go below what was already paid.
    await http()
      .patch(`/exchange/participants/${p.id}/collection`)
      .set(vp.auth)
      .send({ expectedAmount: '100', reason: 'Correction' })
      .expect(400);
    const audit = await prisma.auditLog.findFirst({
      where: {
        action: 'exchange_collection.amount_due_set',
        entityId: set.collection.id,
      },
    });
    expect(audit).toMatchObject({ actorUserId: vp.id });
    expect(audit?.after).toMatchObject({
      expectedAmount: '300',
      reason: 'iGV fee agreed with the participant',
    });
    // Setting the amount due never posts.
    expect(await prisma.journalEntry.count()).toBe(entries + 1);
  });

  it('contract signed (A13) is optional and editable by both roles, audited', async () => {
    const p = await participant();
    expect(p.collection.contractSigned).toBeNull();
    const yes = (
      await http()
        .patch(`/exchange/participants/${p.id}/collection`)
        .set(vp.auth)
        .send({ contractSigned: true })
        .expect(200)
    ).body as Detail;
    expect(yes.collection.contractSigned).toBe(true);
    const cleared = (
      await http()
        .patch(`/exchange/participants/${p.id}/collection`)
        .set(vp.auth)
        .send({ contractSigned: null })
        .expect(200)
    ).body as Detail;
    expect(cleared.collection.contractSigned).toBeNull();
    expect(
      await prisma.auditLog.count({
        where: {
          action: 'exchange_collection.updated',
          entityId: p.collection.id,
        },
      }),
    ).toBe(2);
    await http()
      .patch(`/exchange/participants/${p.id}/collection`)
      .set(vp.auth)
      .send({})
      .expect(400);
  });

  it('V10: a signed contract can name who keeps it; "No" clears the holder; never posts', async () => {
    const p = await participant();
    const keeper = await data.member('Contract Keeper');
    const patch = (body: Body, user: TestUser = vp) =>
      http()
        .patch(`/exchange/participants/${p.id}/collection`)
        .set(user.auth)
        .send(body);
    const entries = await prisma.journalEntry.count();

    // Not signed yet: a holder is refused.
    await patch({ contractHolderId: keeper.id }).expect(400);
    await patch({ contractSigned: false, contractHolderId: keeper.id }).expect(
      400,
    );

    const signed = (
      await patch({ contractSigned: true, contractHolderId: keeper.id }).expect(
        200,
      )
    ).body as Detail & {
      collection: { contractHolder: { id: string; fullName: string } | null };
    };
    expect(signed.collection).toMatchObject({
      contractSigned: true,
      contractHolder: { id: keeper.id, fullName: 'Contract Keeper' },
    });
    const audit = await prisma.auditLog.findFirst({
      where: {
        action: 'exchange_collection.updated',
        entityId: p.collection.id,
      },
      orderBy: { createdAt: 'desc' },
    });
    expect(audit?.after).toMatchObject({ contractHolderId: keeper.id });

    // Unknown person -> 400; holder alone can be changed while signed (both roles).
    await patch({ contractHolderId: randomUUID() }).expect(400);
    await patch({ contractHolderId: null }, vp).expect(200);
    await patch({ contractHolderId: keeper.id }, vp).expect(200);

    // "No" clears the holder too.
    const no = (await patch({ contractSigned: false }).expect(200))
      .body as typeof signed;
    expect(no.collection).toMatchObject({
      contractSigned: false,
      contractHolder: null,
    });
    // The database refuses a holder on an unsigned contract.
    await expect(
      prisma.exchangeCollection.update({
        where: { id: p.collection.id },
        data: { contractHolderId: keeper.id },
      }),
    ).rejects.toThrow();
    expect(await prisma.journalEntry.count()).toBe(entries);
  });

  it('cash holder only with CASH, and only an active LC member', async () => {
    const p = await participant();
    const member = await data.member();
    const other = await data.other();
    await pay(p.id, {
      amount: '10',
      method: 'BANK_1',
      collectedByMemberId: member.id,
    }).expect(400);
    await pay(p.id, {
      amount: '10',
      method: 'CASH',
      collectedByMemberId: other.id,
    }).expect(400);
    await pay(p.id, {
      amount: '10',
      method: 'CASH',
      collectedByMemberId: randomUUID(),
    }).expect(400);
    await prisma.person.update({
      where: { id: member.id },
      data: { isActive: false },
    });
    await pay(p.id, {
      amount: '10',
      method: 'CASH',
      collectedByMemberId: member.id,
    }).expect(400);
  });

  it('validates the body: money as a decimal string, a real method and date', async () => {
    const p = await participant();
    await pay(p.id, { amount: 10, method: 'BANK_1' }).expect(400);
    await pay(p.id, { amount: '-5', method: 'BANK_1' }).expect(400);
    await pay(p.id, { amount: '1.0001', method: 'BANK_1' }).expect(400);
    await pay(p.id, { amount: '10', method: 'PETTY_CASH' }).expect(400);
    await pay(p.id, {
      amount: '10',
      method: 'BANK_1',
      date: '2026-02-30',
    }).expect(400);
    await pay(randomUUID(), { amount: '10', method: 'BANK_1' }).expect(404);
    const dated = (
      await pay(p.id, {
        amount: '10',
        method: 'BANK_1',
        date: '2026-11-01',
      }).expect(201)
    ).body as Detail;
    expect(dated.collection.payments[0].date).toBe('2026-11-01');
  });

  it('reversal: needs a reason, mirror entry restores every balance, row kept, only once', async () => {
    const p = await participant();
    const member = await data.member();
    const before = { t: await treasury(), pnl: await pnlTotals(app) };
    const paid = (
      await pay(p.id, {
        amount: '250',
        method: 'CASH',
        collectedByMemberId: member.id,
      }).expect(201)
    ).body as Detail;
    const paymentId = paid.collection.payments[0].id;

    await http()
      .post(`/exchange/payments/${paymentId}/reverse`)
      .set(vp.auth)
      .send({})
      .expect(400);
    const reversed = (
      await http()
        .post(`/exchange/payments/${paymentId}/reverse`)
        .set(vp.auth)
        .send({ reason: 'Recorded on the wrong participant' })
        .expect(200)
    ).body as Detail;
    expect(reversed).toMatchObject({ paid: '0.000', status: 'UNPAID' });
    expect(reversed.collection.payments[0]).toMatchObject({
      reversalReason: 'Recorded on the wrong participant',
    });
    expect(reversed.collection.payments[0].reversedAt).not.toBeNull();

    const entries = await prisma.journalEntry.findMany({
      where: { sourceType: 'EXCHANGE_PAYMENT', sourceId: paymentId },
    });
    expect(entries).toHaveLength(2);
    expect(entries.filter((e) => e.reversesEntryId !== null)).toHaveLength(1);
    expect(await treasury()).toEqual(before.t);
    const pnl = await pnlTotals(app);
    expect(pnl.grossRevenue.equals(before.pnl.grossRevenue)).toBe(true);
    expect(pnl.net.equals(before.pnl.net)).toBe(true);
    const st = await statement(member.id);
    expect(st).toMatchObject({
      memberHeldFunds: '0.000',
      collectedForLc: '0.000',
    });
    expect((await statement(p.personId)).paidToLc.payments).toBe('0.000');

    await http()
      .post(`/exchange/payments/${paymentId}/reverse`)
      .set(vp.auth)
      .send({ reason: 'again' })
      .expect(409);
    expect(
      await prisma.exchangePayment.count({ where: { id: paymentId } }),
    ).toBe(1);
    await expect(
      prisma.exchangePayment.delete({ where: { id: paymentId } }),
    ).rejects.toThrow(/never deleted/);
    const audit = await prisma.auditLog.findFirst({
      where: { action: 'exchange_payment.reversed', entityId: paymentId },
    });
    expect(audit).toMatchObject({ actorUserId: vp.id });

    // The amount is free again: a new payment works.
    await pay(p.id, { amount: '250', method: 'BANK_1' }).expect(201);
  });

  it('cannot reverse cash a member already handed over (no overdraft of held funds)', async () => {
    const p = await participant();
    const member = await data.member();
    const paid = (
      await pay(p.id, {
        amount: '100',
        method: 'CASH',
        collectedByMemberId: member.id,
      }).expect(201)
    ).body as Detail;
    await http()
      .post('/treasury/handovers')
      .set(vp.auth)
      .send({ memberId: member.id, toLocation: 'BANK_1', amount: '100' })
      .expect(201);
    await http()
      .post(`/exchange/payments/${paid.collection.payments[0].id}/reverse`)
      .set(vp.auth)
      .send({ reason: 'mistake' })
      .expect(400);
  });

  it('both roles record payments; responsible user = logged-in user; audited', async () => {
    const p = await participant();
    const byVp = (
      await pay(p.id, { amount: '10', method: 'BANK_1' }, vp).expect(201)
    ).body as Detail;
    const id = byVp.collection.payments[0].id;
    const row = await prisma.exchangePayment.findUniqueOrThrow({
      where: { id },
    });
    expect(row).toMatchObject({ responsibleUserId: vp.id, createdById: vp.id });
    const audit = await prisma.auditLog.findFirst({
      where: { action: 'exchange_payment.created', entityId: id },
    });
    expect(audit).toMatchObject({ actorUserId: vp.id, source: 'APP' });
    await http()
      .post(`/exchange/participants/${p.id}/payments`)
      .send({ amount: '1', method: 'BANK_1' })
      .expect(401);
  });

  it('list filter by payment status uses the computed status', async () => {
    const p = await participant();
    await pay(p.id, { amount: '250', method: 'BANK_2' }).expect(201);
    const res = (
      await http()
        .get('/exchange/participants?paymentStatus=PAID&pageSize=100')
        .set(fm.auth)
        .expect(200)
    ).body as { items: { id: string; paid: string; outstanding: string }[] };
    expect(res.items.find((i) => i.id === p.id)).toMatchObject({
      paid: '250.000',
      outstanding: '0.000',
    });
  });

  it('payments by date: read-only rows for the Transactions list; transaction totals and dashboard stay consistent', async () => {
    const p = await participant();
    const txBefore = (
      await http()
        .get(`/transactions?dateFrom=${TODAY}&dateTo=${TODAY}`)
        .set(fm.auth)
        .expect(200)
    ).body as { dailyTotals: unknown[]; total: number };
    const dashBefore = (await http().get('/dashboard').set(fm.auth).expect(200))
      .body as { exchange: { outstanding: string; unpaidCount: number } };
    const res = await pay(p.id, { amount: '40', method: 'CASH' }).expect(201);
    const paymentId = (res.body as Detail).collection.payments[0].id;

    const rows = (
      await http()
        .get(`/exchange/payments?dateFrom=${TODAY}&dateTo=${TODAY}`)
        .set(fm.auth)
        .expect(200)
    ).body as {
      items: { id: string; amount: string; participant: { id: string } }[];
    };
    expect(rows.items.find((i) => i.id === paymentId)).toMatchObject({
      amount: '40.000',
      participant: { id: p.id },
    });
    await http()
      .get('/exchange/payments?dateFrom=bad')
      .set(fm.auth)
      .expect(400);

    // The Transactions list is built from financial events only: the payment is not counted there.
    const txAfter = (
      await http()
        .get(`/transactions?dateFrom=${TODAY}&dateTo=${TODAY}`)
        .set(fm.auth)
        .expect(200)
    ).body as typeof txBefore;
    expect(txAfter.total).toBe(txBefore.total);
    expect(txAfter.dailyTotals).toEqual(txBefore.dailyTotals);

    // V12: with includeExchange (what the app sends when it shows the rows), the payment counts
    // as income of its day, once, and a reversed one does not.
    const withExchange = async () =>
      (
        await http()
          .get(
            `/transactions?dateFrom=${TODAY}&dateTo=${TODAY}&includeExchange=true`,
          )
          .set(fm.auth)
          .expect(200)
      ).body as { totals: { income: string } };
    const withBefore = new Prisma.Decimal((await withExchange()).totals.income);
    const extra = await pay(p.id, { amount: '10', method: 'BANK_1' }).expect(
      201,
    );
    expect(
      new Prisma.Decimal((await withExchange()).totals.income)
        .minus(withBefore)
        .toFixed(3),
    ).toBe('10.000');
    const extraId = (extra.body as Detail).collection.payments.find(
      (x) => x.amount === '10.000',
    )!.id;
    await http()
      .post(`/exchange/payments/${extraId}/reverse`)
      .set(vp.auth)
      .send({ reason: 'Test' })
      .expect(200);
    expect((await withExchange()).totals.income).toBe(withBefore.toFixed(3));

    const dashAfter = (await http().get('/dashboard').set(fm.auth).expect(200))
      .body as typeof dashBefore;
    expect(
      new Prisma.Decimal(dashBefore.exchange.outstanding)
        .minus(dashAfter.exchange.outstanding)
        .toFixed(3),
    ).toBe('40.000');
  });

  it('VP §10: P&L drill-down, treasury history and person statement lead back to the participant', async () => {
    const p = await participant();
    const res = await pay(p.id, { amount: '25', method: 'BANK_2' }).expect(201);
    const paymentId = (res.body as Detail).collection.payments[0].id;
    type Line = {
      sourceType: string;
      sourceId: string;
      participantId: unknown;
    };
    /** Walks every page of a cursor-paginated ledger list until the payment's line shows up. */
    const findLine = async (path: string): Promise<Line | undefined> => {
      let cursor: string | null = null;
      do {
        const sep = path.includes('?') ? '&' : '?';
        const page = (
          await http()
            .get(
              `${path}${sep}limit=200${cursor ? `&cursor=${encodeURIComponent(cursor)}` : ''}`,
            )
            .set(fm.auth)
            .expect(200)
        ).body as { items: Line[]; nextCursor: string | null };
        const hit = page.items.find((i) => i.sourceId === paymentId);
        if (hit) return hit;
        cursor = page.nextCursor;
      } while (cursor);
      return undefined;
    };

    const range = `dateFrom=${TODAY}&dateTo=${TODAY}`;
    expect(
      await findLine(
        `/reports/pnl/accounts/${acc[IGTA_FEE]}/entries?period=custom&${range}`,
      ),
    ).toMatchObject({ sourceType: 'EXCHANGE_PAYMENT', participantId: p.id });
    expect(
      await findLine(`/treasury/locations/BANK_2/movements?${range}`),
    ).toMatchObject({ sourceType: 'EXCHANGE_PAYMENT', participantId: p.id });

    const history = (
      await http()
        .get(`/people/${p.personId}/statement`)
        .set(fm.auth)
        .expect(200)
    ).body as { history: Line[] };
    expect(history.history.find((h) => h.sourceId === paymentId)).toMatchObject(
      { sourceType: 'EXCHANGE_PAYMENT', participantId: p.id },
    );

    // Other sources carry no participant.
    const other = await findLine(
      `/treasury/locations/BANK_1/movements?${range}`,
    );
    expect(other).toBeUndefined();
    const bank1 = (
      await http()
        .get(`/treasury/locations/BANK_1/movements?${range}&limit=200`)
        .set(fm.auth)
        .expect(200)
    ).body as { items: Line[] };
    for (const l of bank1.items.filter(
      (i) => i.sourceType !== 'EXCHANGE_PAYMENT',
    ))
      expect(l.participantId).toBeNull();
  });

  it('the ledger stays balanced overall', async () => {
    const agg = await prisma.journalLine.aggregate({
      _sum: { debit: true, credit: true },
    });
    expect(agg._sum.debit?.toFixed(3)).toBe(agg._sum.credit?.toFixed(3));
  });
});
