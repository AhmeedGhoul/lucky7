import { INestApplication, Logger } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { Clock } from '../src/common/clock';
import { ExchangeSyncService } from '../src/exchange/exchange-sync.service';
import { GIS_CLIENT } from '../src/exchange/exchange.tokens';
import { GisApplication } from '../src/exchange/gis.types';
import { PrismaService } from '../src/prisma/prisma.service';
import { FAKE_GIS_TOKEN, FakeGis, fixture } from './fake-gis';
import { pnlTotals, TestData, TestUser } from './helpers';

/**
 * GIS exchange sync (gap analysis §5) against recorded GIS responses — never the real API.
 * The tests run in order: each one builds on the database state left by the previous ones.
 */
const NOW = new Date('2026-11-07T10:00:00Z');
/** Application ids used by this suite's fixtures. */
const OUR_IDS = /^[12]0\d\d$/;

type Body = Record<string, unknown>;
type Page = {
  data: { allOpportunityApplication: { data: GisApplication[]; paging: Body } };
};
interface ListItem {
  applicationId: string;
  direction: string;
  expected: string | null;
  needsReview: boolean;
  status: string;
}

/** A copy of a fixture page with some rows changed. */
function withRows(
  name: string,
  change: (rows: GisApplication[]) => GisApplication[],
): Page {
  const f = structuredClone(fixture(name)) as unknown as Page;
  f.data.allOpportunityApplication.data = change(
    f.data.allOpportunityApplication.data,
  );
  return f;
}

describe('Exchange sync (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let vp: TestUser;
  let fm: TestUser;
  let sync: ExchangeSyncService;
  const gis = new FakeGis();
  const logs: string[] = [];

  const http = () => request(app.getHttpServer());
  const syncNow = async () =>
    (await http().post('/exchange/sync').set(vp.auth).expect(200)).body as {
      runs: Body[];
    };
  const run = (body: { runs: Body[] }, stream: 'OGX' | 'ICX') =>
    body.runs.find((r) => r.stream === stream)!;
  const participant = (applicationId: string) =>
    prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId },
      include: { collection: { include: { payments: true } } },
    });
  const state = (stream: 'OGX' | 'ICX') =>
    prisma.exchangeSyncState.findUnique({ where: { stream } });

  beforeAll(async () => {
    // Turn the sync on for this suite only (test-env.ts turns it off), before the app loads its config.
    process.env.EXCHANGE_SYNC_ENABLED = 'true';
    const { AppModule } =
      jest.requireActual<typeof import('../src/app.module')>(
        '../src/app.module',
      );
    const { configureApp } =
      jest.requireActual<typeof import('../src/app.setup')>('../src/app.setup');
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
    sync = app.get(ExchangeSyncService);
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    // Other suites share this database and may have synced already: start with no watermark.
    await prisma.exchangeSyncState.deleteMany({});
    for (const m of ['log', 'error', 'warn', 'debug', 'verbose'] as const)
      jest.spyOn(Logger.prototype, m).mockImplementation((...a: unknown[]) => {
        logs.push(
          a
            .map((x) =>
              x instanceof Error ? `${x.message} ${x.stack}` : String(x),
            )
            .join(' '),
        );
      });
  });

  beforeEach(() => {
    gis.reset();
    gis.pages.OGX = [fixture('ogx-page-1'), fixture('ogx-page-2')];
    gis.pages.ICX = [fixture('icx-page-1')];
  });

  afterAll(async () => {
    jest.restoreAllMocks();
    await app?.close();
    process.env.EXCHANGE_SYNC_ENABLED = 'false';
  });

  it('Finance Manager cannot start a sync (403); nothing is fetched', async () => {
    await http().post('/exchange/sync').set(fm.auth).expect(403);
    expect(gis.calls).toHaveLength(0);
  });

  it('first run: from the 1st of the month, all pages, deduped, amount-due records, nothing posted', async () => {
    const entriesBefore = await prisma.journalEntry.count();
    const pnlBefore = await pnlTotals(app);

    const body = await syncNow();

    const ogx = run(body, 'OGX');
    expect(ogx).toMatchObject({
      status: 'SUCCESS',
      trigger: 'MANUAL',
      triggeredById: vp.id,
      windowFrom: '2026-11-01',
      windowTo: '2026-11-08',
      pages: 2,
      fetched: 5, // application 1003 is on both pages
      inserted: 4,
      updated: 0,
      flagged: 4, // no outgoing fee yet (Q4) -> every OGX amount due is "to be set"
    });
    expect(
      gis.calls.filter((c) => c.stream === 'OGX').map((c) => c.page),
    ).toEqual([1, 2]);
    expect(gis.calls[0].body.variables).toMatchObject({
      lc: 1270,
      from: '2026-11-01',
      perPage: 3000,
    });

    expect(run(body, 'ICX')).toMatchObject({
      status: 'SUCCESS',
      pages: 1,
      inserted: 4,
      flagged: 2,
    });

    // Watermark = max date observed in the results.
    expect((await state('OGX'))?.watermark?.toISOString()).toBe(
      '2026-11-05T15:30:00.000Z',
    );
    expect((await state('ICX'))?.watermark?.toISOString()).toBe(
      '2026-11-05T09:00:00.000Z',
    );

    // Being approved or realized is not income: no journal entry, P&L unchanged.
    expect(await prisma.journalEntry.count()).toBe(entriesBefore);
    const pnlAfter = await pnlTotals(app);
    expect(pnlAfter.grossRevenue.equals(pnlBefore.grossRevenue)).toBe(true);
    expect(pnlAfter.net.equals(pnlBefore.net)).toBe(true);
  });

  it('fees: iGTa short 250, iGTe long 350; iGV and outgoing are "to be set" and flagged', async () => {
    const igta = await participant('2001');
    expect(igta.collection?.expectedAmount?.toFixed(3)).toBe('250.000');
    expect(igta.needsReview).toBe(false);
    expect(
      (await participant('2002')).collection?.expectedAmount?.toFixed(3),
    ).toBe('350.000');
    for (const id of ['2003', '1001']) {
      const p = await participant(id);
      expect(p.collection?.expectedAmount).toBeNull();
      expect(p.needsReview).toBe(true);
      expect(p.reviewReasons).toContain('FEE_TO_BE_SET');
    }
    expect((await participant('1004')).reviewReasons).toEqual([
      'UNKNOWN_DURATION',
      'FEE_TO_BE_SET',
    ]);
    const unknown = await participant('2004');
    expect(unknown.category).toBeNull();
    expect(unknown.reviewReasons).toContain('UNKNOWN_PROGRAMME');
  });

  it('A2: revenue account is Partner Fee for incoming and Program Fee for outgoing', async () => {
    const acc = await data.accounts();
    expect((await participant('2001')).collection?.revenueAccountId).toBe(
      acc['LC | Direct Revenue: iGTa Partner Fee'],
    );
    expect((await participant('1001')).collection?.revenueAccountId).toBe(
      acc['LC | Direct Revenue: oGV Program Fee'],
    );
  });

  it('A19: each participant is linked to a Person of type OTHER, audited as API_SYNC', async () => {
    const p = await participant('1002');
    const person = await prisma.person.findUniqueOrThrow({
      where: { id: p.personId! },
    });
    expect(person).toMatchObject({
      type: 'OTHER',
      gisPersonId: '502',
      fullName: 'Test Outgoing Two',
    });
    const audit = await prisma.auditLog.findFirst({
      where: {
        entityType: 'ExchangeParticipant',
        entityId: p.id,
        action: 'exchange_participant.created',
      },
    });
    expect(audit).toMatchObject({ source: 'API_SYNC', actorUserId: vp.id });
  });

  it('reuses an existing person by GIS person id', async () => {
    const existing = await prisma.person.create({
      data: { type: 'OTHER', fullName: 'Known Person', gisPersonId: '777' },
    });
    gis.pages.ICX = [
      withRows('icx-page-1', (rows) => [
        ...rows,
        { ...rows[0], id: '2005', person: { ...rows[0].person, id: '777' } },
      ]),
    ];
    const body = await syncNow();
    expect(run(body, 'ICX').inserted).toBe(1);
    expect((await participant('2005')).personId).toBe(existing.id);
    expect(await prisma.person.count({ where: { gisPersonId: '777' } })).toBe(
      1,
    );
  });

  it('second run re-reads a 48h overlap; already known applications are not duplicated', async () => {
    const before = await prisma.exchangeParticipant.count();
    const people = await prisma.person.count();
    const body = await syncNow();
    // OGX watermark 2026-11-05 15:30 UTC − 48h = 2026-11-03 (Tunis date).
    expect(run(body, 'OGX')).toMatchObject({
      status: 'SUCCESS',
      windowFrom: '2026-11-03',
      inserted: 0,
      updated: 0,
      unchanged: 4,
    });
    expect(gis.calls[0].body.variables?.from).toBe('2026-11-03');
    expect(await prisma.exchangeParticipant.count()).toBe(before);
    expect(await prisma.person.count()).toBe(people);
  });

  it('status regression: GIS fields updated, flagged, amount due and payments untouched', async () => {
    const p = await participant('1002');
    // A payment recorded by the Finance team (phase P7 will add its endpoint and posting).
    await prisma.exchangePayment.create({
      data: {
        collectionId: p.collection!.id,
        amount: new Prisma.Decimal('50.000'),
        date: new Date('2026-11-06T00:00:00Z'),
        method: 'CASH',
        responsibleUserId: vp.id,
        createdById: vp.id,
      },
    });
    await prisma.exchangeCollection.update({
      where: { id: p.collection!.id },
      data: { expectedAmount: new Prisma.Decimal('400.000') },
    });
    gis.pages.OGX = [
      withRows('ogx-page-1', (rows) =>
        rows.map((r) =>
          r.id === '1002'
            ? { ...r, current_status: 'withdrawn', host_lc_name: 'Porto' }
            : r,
        ),
      ),
      fixture('ogx-page-2'),
    ];
    const count = await prisma.exchangeParticipant.count();

    const body = await syncNow();

    expect(run(body, 'OGX')).toMatchObject({
      status: 'SUCCESS',
      updated: 1,
      unchanged: 3,
    });
    const after = await participant('1002');
    expect(after).toMatchObject({
      gisStatus: 'withdrawn',
      hostLc: 'Porto',
      needsReview: true,
    });
    expect(after.reviewReasons).toContain('STATUS_REGRESSED');
    expect(after.collection?.expectedAmount?.toFixed(3)).toBe('400.000');
    expect(after.collection?.payments.map((x) => x.amount.toFixed(3))).toEqual([
      '50.000',
    ]);
    expect(await prisma.exchangeParticipant.count()).toBe(count); // never deletes

    const audit = await prisma.auditLog.findFirst({
      where: { entityId: after.id, action: 'exchange_participant.updated' },
    });
    expect(audit?.before).toMatchObject({ gisStatus: 'approved' });
    expect(audit?.after).toMatchObject({ gisStatus: 'withdrawn' });

    // The detail shows the payment as computed amounts (strings), never stored totals.
    const detail = (
      await http()
        .get(`/exchange/participants/${after.id}`)
        .set(fm.auth)
        .expect(200)
    ).body as Body;
    expect(detail).toMatchObject({
      expected: '400.000',
      paid: '50.000',
      outstanding: '350.000',
      status: 'PARTIAL',
    });
  });

  it('applications missing from GIS results are never deleted', async () => {
    const count = await prisma.exchangeParticipant.count();
    gis.pages.OGX = [fixture('empty')];
    gis.pages.ICX = [fixture('empty')];
    const body = await syncNow();
    expect(run(body, 'OGX')).toMatchObject({ status: 'SUCCESS', fetched: 0 });
    expect(await prisma.exchangeParticipant.count()).toBe(count);
    // ...and the database refuses deletes outright.
    await expect(prisma.exchangeParticipant.deleteMany({})).rejects.toThrow(
      /never deleted/,
    );
  });

  it('a failed run writes nothing and keeps the watermark (the next run retries the same window)', async () => {
    const watermark = (await state('OGX'))?.watermark;
    gis.pages.OGX = [
      withRows('ogx-page-1', (rows) => [
        ...rows.map((r) =>
          r.id === '1001' ? { ...r, current_status: 'realized' } : r,
        ),
        { ...rows[0], id: '1099', date_approved: '2026-11-07T09:00:00Z' },
      ]),
      fixture('ogx-page-2'),
    ];
    gis.alwaysReply('OGX', 2, { status: 500 });

    const body = await syncNow();

    expect(run(body, 'OGX')).toMatchObject({
      status: 'FAILED',
      error: 'GIS API HTTP 500',
      inserted: 0,
    });
    expect(run(body, 'ICX').status).toBe('SUCCESS'); // the other stream is independent
    expect((await state('OGX'))?.watermark).toEqual(watermark);
    expect((await participant('1001')).gisStatus).toBe('approved');
    expect(
      await prisma.exchangeParticipant.findUnique({
        where: { applicationId: '1099' },
      }),
    ).toBeNull();

    gis.alwaysReply('OGX', 2, null);
    const retry = await syncNow();
    expect(run(retry, 'OGX')).toMatchObject({
      status: 'SUCCESS',
      windowFrom: '2026-11-03',
      inserted: 1,
    });
    expect((await state('OGX'))?.watermark?.toISOString()).toBe(
      '2026-11-07T09:00:00.000Z',
    );
  });

  it('only one run per stream at a time (Postgres advisory lock)', async () => {
    const result = await prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext('exchange-sync:OGX'))`;
      return sync.runStream('OGX', 'CRON');
    });
    expect(result.status).toBe('SKIPPED_LOCKED');
    expect(gis.calls).toHaveLength(0);
    // The lock is per stream: ICX still runs.
    expect((await sync.runStream('ICX', 'CRON')).status).toBe('SUCCESS');
  });

  it('manual sync answers 409 when the sync is turned off', async () => {
    const spy = jest.spyOn(sync, 'enabled', 'get').mockReturnValue(false);
    await http().post('/exchange/sync').set(vp.auth).expect(409);
    spy.mockRestore();
  });

  it('the token never appears in logs, errors, the sync log or the audit log', async () => {
    gis.alwaysReply('ICX', 1, {
      status: 200,
      body: {
        errors: [{ message: `Invalid token ${FAKE_GIS_TOKEN}` }],
        data: null,
      },
    });
    const body = await syncNow();
    expect(run(body, 'ICX').status).toBe('FAILED');
    expect(run(body, 'ICX').error).toContain('[REDACTED]');

    const runs = await http()
      .get('/exchange/sync-runs?pageSize=100')
      .set(fm.auth)
      .expect(200);
    const dbRuns = await prisma.exchangeSyncRun.findMany();
    const audits = await prisma.auditLog.findMany();
    for (const text of [
      JSON.stringify(body),
      runs.text,
      JSON.stringify(dbRuns),
      JSON.stringify(audits),
      logs.join('\n'),
    ])
      expect(text).not.toContain(FAKE_GIS_TOKEN);
  });

  describe('read endpoints (both roles)', () => {
    /** Only this suite's applications (other suites add their own to the shared database). */
    const list = async (qs: string, user = fm) => {
      const body = (
        await http()
          .get(`/exchange/participants?pageSize=100&${qs}`)
          .set(user.auth)
          .expect(200)
      ).body as { items: ListItem[]; total: number };
      return {
        ...body,
        items: body.items.filter((i) => OUR_IDS.test(i.applicationId)),
      };
    };

    it('filters by direction, category, duration, payment status, needsReview and search', async () => {
      expect(
        (await list('direction=ICX')).items.every((i) => i.direction === 'ICX'),
      ).toBe(true);
      const igta = await list('category=IGTA&duration=SHORT');
      expect(igta.items.map((i) => i.applicationId).sort()).toEqual([
        '2001',
        '2005',
      ]);
      expect(igta.items[0]).toMatchObject({
        expected: '250.000',
        paid: '0.000',
        status: 'UNPAID',
      });
      expect(
        (await list('paymentStatus=PARTIAL')).items.map((i) => i.applicationId),
      ).toEqual(['1002']);
      expect(
        (await list('paymentStatus=TO_BE_SET')).items.every(
          (i) => i.expected === null,
        ),
      ).toBe(true);
      const review = await list('needsReview=false');
      expect(review.items.every((i) => i.needsReview === false)).toBe(true);
      expect(
        (await list('search=incoming%20two')).items.map((i) => i.applicationId),
      ).toEqual(['2002']);
      expect((await list('search=1004', vp)).items).toHaveLength(1);
    });

    it('returns a summary of the filtered set and OGX/ICX counts (ignoring the segment)', async () => {
      const all = (
        await http()
          .get('/exchange/participants?pageSize=1')
          .set(fm.auth)
          .expect(200)
      ).body as {
        total: number;
        counts: { OGX: number; ICX: number };
        summary: { expected: string; paid: string; outstanding: string };
      };
      expect(all.counts.OGX + all.counts.ICX).toBe(all.total);
      const icx = (
        await http()
          .get('/exchange/participants?pageSize=1&direction=ICX')
          .set(fm.auth)
          .expect(200)
      ).body as typeof all;
      expect(icx.total).toBe(all.counts.ICX);
      expect(icx.counts).toEqual(all.counts);
      // One row: iGTa short, nothing paid yet.
      const one = (
        await http()
          .get('/exchange/participants?search=2005')
          .set(fm.auth)
          .expect(200)
      ).body as typeof all;
      expect(one.summary).toEqual({
        expected: '250.000',
        paid: '0.000',
        outstanding: '250.000',
      });
      for (const v of Object.values(all.summary))
        expect(v).toMatch(/^\d+\.\d{3}$/);
    });

    it('filters by linked person', async () => {
      const p = await participant('2001');
      const r = await list(`personId=${p.personId}`);
      expect(r.items.map((i) => i.applicationId)).toEqual(['2001']);
      await http()
        .get('/exchange/participants?personId=nope')
        .set(fm.auth)
        .expect(400);
    });

    it('rejects bad filters', async () => {
      await http()
        .get('/exchange/participants?category=XYZ')
        .set(fm.auth)
        .expect(400);
      await http()
        .get('/exchange/participants?paymentStatus=SOME')
        .set(fm.auth)
        .expect(400);
    });

    it('detail has GIS data and the amount due, never the raw payload', async () => {
      const p = await participant('1003');
      const d = (
        await http()
          .get(`/exchange/participants/${p.id}`)
          .set(fm.auth)
          .expect(200)
      ).body as Body;
      expect(d).toMatchObject({
        applicationId: '1003',
        category: 'OGTE',
        duration: 'LONG',
        slotStart: '2026-12-01',
        slotEnd: '2027-06-01',
        status: 'TO_BE_SET',
        collection: {
          payments: [],
          revenueAccount: { name: 'LC | Direct Revenue: oGTe Program Fee' },
        },
      });
      expect(d.raw).toBeUndefined();
      await http()
        .get(`/exchange/participants/${randomUUID()}`)
        .set(fm.auth)
        .expect(404);
    });

    it('sync runs are listed newest first with stream watermarks', async () => {
      const r = (
        await http()
          .get('/exchange/sync-runs?stream=OGX')
          .set(fm.auth)
          .expect(200)
      ).body as {
        items: Body[];
        streams: { stream: string }[];
      };
      expect(r.items.every((i) => i.stream === 'OGX')).toBe(true);
      expect(r.streams.map((s) => s.stream).sort()).toEqual(['ICX', 'OGX']);
      expect(
        typeof (r as unknown as { syncEnabled: boolean }).syncEnabled,
      ).toBe('boolean');
    });
  });
});
