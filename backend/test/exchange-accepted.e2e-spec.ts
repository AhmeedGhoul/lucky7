import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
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
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-11-17T10:00:00Z');
type Body = Record<string, unknown>;
type Page = {
  data: { allOpportunityApplication: { data: GisApplication[]; paging: Body } };
};

/** One GIS page with these applications (built from the recorded OGX fixture). */
function page(apps: Partial<GisApplication>[]): Page {
  const f = structuredClone(fixture('ogx-page-1')) as unknown as Page;
  const template = f.data.allOpportunityApplication.data[0];
  f.data.allOpportunityApplication.data = apps.map((a) => ({
    ...template,
    ...a,
    person: { ...template.person, ...a.person },
  }));
  f.data.allOpportunityApplication.paging = { total_pages: 1 };
  return f;
}

const accepted = (
  id: string,
  matched: string,
  status = 'accepted',
): Partial<GisApplication> => ({
  id,
  person: { id: `p-${id}`, full_name: `Accepted ${id}` },
  current_status: 'matched',
  status,
  date_approved: null,
  date_matched: matched,
});

/**
 * V35: OGX applications accepted in GIS are a forecast on the same participant row that becomes
 * the approved one: a payment or contract recorded while accepted is simply there at approval.
 * The forecast is never counted as approved (list, Home, notifications).
 */
describe('OGX accepted forecast (V35, e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let sync: ExchangeSyncService;
  let data: TestData;
  let vp: TestUser;
  let viewer: TestUser;
  const gis = new FakeGis();
  const http = () => request(app.getHttpServer());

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
    sync = app.get(ExchangeSyncService);
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    viewer = await data.user(Role.VIEWER);
  });

  afterAll(async () => {
    await app.close();
  });

  const forecast = async (user: TestUser = vp) =>
    (await http().get('/exchange/accepted').set(user.auth).expect(200))
      .body as {
      month: string;
      accepted: Body[];
      left: Body[];
      summary: { count: number; thisMonth: number; expected: string };
    };
  const ids = (rows: Body[]) => rows.map((r) => r.applicationId);

  it('lists this month only, newest first, with the three GIS steps (V37)', async () => {
    gis.pages.ACCEPTED = [
      page([
        accepted('7001', '2026-11-10T09:00:00Z'),
        accepted('7004', '2026-11-12T09:00:00Z', 'matched'), // accepted by host only
        accepted('7005', '2026-11-11T09:00:00Z', 'approved_ep_manager'), // GT, by home
        accepted('7002', '2026-10-20T09:00:00Z'), // an earlier month: not shown
      ]),
    ];
    const r = await sync.refreshAccepted(null);
    expect(r).toMatchObject({ accepted: 4, reused: false });
    const f = await forecast(viewer); // every role reads it
    expect(f.month).toBe('2026-11');
    expect(ids(f.accepted)).toEqual(['7004', '7005', '7001']);
    expect(f.summary).toMatchObject({ count: 3, thisMonth: 3 });
    expect(f.accepted.map((a) => a.gisStage)).toEqual([
      'matched',
      'approved_ep_manager',
      'accepted',
    ]);
    expect(f.accepted[0]).toMatchObject({ accepted: true });
    // GIS was asked for the three accepted steps, accepted by host this month.
    const call = gis.calls.at(-1)?.body as {
      query: string;
      variables: Body;
    };
    expect(call.query).toContain(
      'statuses: ["matched","accepted","approved_ep_manager"]',
    );
    expect(call.query).toContain('date_matched: { from: $from to: $to }');
    expect(call.variables).toMatchObject({
      from: '2026-11-01',
      to: '2026-11-18',
    });
  });

  it('the forecast is never counted as approved', async () => {
    const list = (
      await http()
        .get('/exchange/participants?direction=OGX&pageSize=100')
        .set(vp.auth)
        .expect(200)
    ).body as { items: Body[] };
    expect(ids(list.items)).not.toContain('7001');
    const home = (await http().get('/dashboard').set(vp.auth).expect(200))
      .body as Body;
    expect(JSON.stringify(home)).not.toContain('Accepted 7001');
  });

  it('paid while accepted, then approved: the same record, the payment already there', async () => {
    const row = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId: '7001' },
    });
    await http()
      .post(`/exchange/participants/${row.id}/payments`)
      .set(vp.auth)
      .send({ amount: '100', method: 'BANK_1' })
      .expect(201);

    // GIS approves it: the normal OGX sync sees the same application id.
    gis.pages.OGX = [
      page([
        {
          ...accepted('7001', '2026-11-10T09:00:00Z'),
          current_status: 'approved',
          date_approved: '2026-11-16T09:00:00Z',
        },
      ]),
    ];
    expect((await sync.runStream('OGX', 'CRON')).status).toBe('SUCCESS');
    const after = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId: '7001' },
      include: { collection: { include: { payments: true } } },
    });
    expect(after.id).toBe(row.id);
    expect(after.collection?.payments).toHaveLength(1);
    expect(after.dateApproved).not.toBeNull();

    const f = await forecast();
    expect(ids(f.accepted)).not.toContain('7001');
    const list = (
      await http()
        .get('/exchange/participants?direction=OGX&pageSize=100')
        .set(vp.auth)
        .expect(200)
    ).body as { items: Body[] };
    expect(ids(list.items)).toContain('7001');
  });

  it('no longer accepted: out of the forecast; if they paid, kept aside and flagged', async () => {
    // 7004 and 7005 (nothing paid) are no longer in GIS's list: they leave at once. 7002 (an
    // earlier month, not asked for) is left as it is.
    gis.pages.ACCEPTED = [page([accepted('7003', '2026-11-12T09:00:00Z')])];
    expect((await sync.refreshAccepted(null)).left).toBe(2);
    expect(
      (
        await prisma.exchangeParticipant.findUniqueOrThrow({
          where: { applicationId: '7002' },
        })
      ).leftAcceptedAt,
    ).toBeNull();
    const paid = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId: '7003' },
    });
    await http()
      .post(`/exchange/participants/${paid.id}/payments`)
      .set(vp.auth)
      .send({ amount: '50', method: 'BANK_1' })
      .expect(201);

    // 7003 (paid) leaves too.
    gis.pages.ACCEPTED = [page([])];
    const r = await sync.refreshAccepted(null);
    expect(r.left).toBe(1);
    const f = await forecast();
    expect(ids(f.accepted)).toEqual([]);
    expect(ids(f.left)).toEqual(['7003']);
    const flagged = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId: '7003' },
    });
    expect(flagged.needsReview).toBe(true);
    expect(flagged.reviewReasons).toContain('LEFT_ACCEPTED');
  });

  it('accepted again: back in the forecast', async () => {
    gis.pages.ACCEPTED = [page([accepted('7004', '2026-11-12T09:00:00Z')])];
    await sync.refreshAccepted(null);
    expect(ids((await forecast()).accepted)).toContain('7004');
  });

  it('a refresh in the last 2 minutes is reused', async () => {
    const calls = gis.calls.length;
    const r = await sync.refreshAccepted(null, 120_000);
    expect(r.reused).toBe(true);
    expect(gis.calls.length).toBe(calls);
  });
});
