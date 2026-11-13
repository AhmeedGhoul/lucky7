import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { ExchangeCategory, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-11-13T10:00:00Z');
// A month no other suite pays or calculates (acceptance: 2026-01..05, National Committee:
// 2026-06..09, and it only checks that October stays "not calculated").
const MONTH = '2026-10';

type Body = Record<string, unknown>;

/**
 * VP decision V22: a re-approved OGX participant owes nothing and is never counted by the
 * National Committee; "Reported to the NC" stays a notification until answered Yes.
 */
describe('Re-approved exchange participants (e2e, V22)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;
  let first: string;
  let second: string;
  let incoming: string;
  let programFee: string;
  const http = () => request(app.getHttpServer());

  async function participant(category: ExchangeCategory, name: string) {
    const ogx = category.startsWith('O');
    const at = new Date(`${MONTH}-10T10:00:00Z`);
    const p = await prisma.exchangeParticipant.create({
      data: {
        applicationId: `reapd-${randomUUID()}`,
        gisPersonId: 'p',
        fullName: name,
        direction: ogx ? 'OGX' : 'ICX',
        category,
        gisStatus: ogx ? 'approved' : 'realized',
        dateApproved: ogx ? at : null,
        dateRealized: ogx ? null : at,
        raw: {},
        lastSeenAt: NOW,
        collection: {
          create: { expectedAmount: '200', revenueAccountId: programFee },
        },
      },
    });
    return p.id;
  }

  const reapproval = (id: string, body: Body, user = vp) =>
    http()
      .patch(`/exchange/participants/${id}/reapproval`)
      .set(user.auth)
      .send(body);
  const get = async (id: string) =>
    (await http().get(`/exchange/participants/${id}`).set(vp.auth).expect(200))
      .body as Body & {
      collection: Body;
      pendingApprovals: { id: string }[];
    };
  const ncTotal = async () =>
    (
      (
        await http()
          .get(`/national-committee/${MONTH}`)
          .set(vp.auth)
          .expect(200)
      ).body as { liveTotal: string }
    ).liveTotal;
  const notifications = async (user = vp) =>
    (
      (await http().get('/notifications').set(user.auth).expect(200)).body as {
        items: { id: string; kind: string; target: Body }[];
      }
    ).items.filter((n) => n.kind === 'REAPPROVAL_NOT_REPORTED');

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    viewer = await data.user(Role.VIEWER);
    programFee = (await data.accounts())[
      'LC | Direct Revenue: oGV Program Fee'
    ];
    first = await participant('OGV', 'Reapd One');
    second = await participant('OGV', 'Reapd Two');
    incoming = await participant('IGV', 'Reapd Incoming');
  });

  afterAll(async () => {
    await app.close();
  });

  it('the NC counts every APD and realization of the month, paid or not', async () => {
    // 798.180 fixed + 2 oGV × 67 + 1 iGV × 50; nobody has paid anything.
    expect(await ncTotal()).toBe('982.180');
  });

  it('re-approved: amount due 0, status REAPPROVED, out of the NC count; nothing posts', async () => {
    const entries = await prisma.journalEntry.count();
    const res = await reapproval(first, { reapproved: true }).expect(200);
    expect(res.body).toMatchObject({
      reapproved: true,
      reportedToNc: false,
      status: 'REAPPROVED',
      expected: '0.000',
      outstanding: '0.000',
    });
    expect(
      (res.body as { collection: Body }).collection.reapprovedAt,
    ).not.toBeNull();
    expect(await prisma.journalEntry.count()).toBe(entries);
    expect(await ncTotal()).toBe('915.180'); // one oGV (67) less
    expect(
      await prisma.auditLog.count({
        where: { action: 'exchange_collection.reapproved' },
      }),
    ).toBeGreaterThan(0);
  });

  it('a re-approved participant takes no payment and no amount-due correction', async () => {
    await http()
      .post(`/exchange/participants/${first}/payments`)
      .set(vp.auth)
      .send({ amount: '10', method: 'BANK_1' })
      .expect(409);
    await http()
      .patch(`/exchange/participants/${first}/collection`)
      .set(vp.auth)
      .send({ expectedAmount: '100', reason: 'test' })
      .expect(409);
  });

  it('not reported to the NC: a notification that stays until it is reported', async () => {
    const items = await notifications();
    expect(items.map((n) => n.target)).toContainEqual({
      screen: 'participant',
      id: first,
    });
    expect((await notifications(fm)).length).toBeGreaterThan(0);
  });

  it('a Finance Manager\'s "reported" answer waits for VP Finance, then the notification goes', async () => {
    const res = await reapproval(first, { reportedToNc: true }, fm).expect(200);
    const approval = (res.body as { approval: { id: string; status: string } })
      .approval;
    expect(approval.status).toBe('PENDING');
    expect((await get(first)).reportedToNc).toBe(false);
    expect((await get(first)).pendingApprovals).toHaveLength(1);

    await http()
      .post(`/approvals/${approval.id}/approve`)
      .set(vp.auth)
      .expect(200);
    const p = await get(first);
    expect(p.reportedToNc).toBe(true);
    expect(p.collection.reportedToNcAt).not.toBeNull();
    expect((await notifications()).map((n) => n.target)).not.toContainEqual({
      screen: 'participant',
      id: first,
    });
  });

  it('refused: ICX participant, viewer, "reported" before re-approval, already paid', async () => {
    await reapproval(incoming, { reapproved: true }).expect(400);
    await reapproval(second, { reapproved: true }, viewer).expect(403);
    await reapproval(second, { reportedToNc: true }).expect(400);
    await reapproval(second, {}).expect(400);

    await data.fund(vp, 'BANK_1');
    await http()
      .post(`/exchange/participants/${second}/payments`)
      .set(vp.auth)
      .send({ amount: '50', method: 'BANK_1' })
      .expect(201);
    await reapproval(second, { reapproved: true }).expect(409);
    expect((await get(second)).status).toBe('PARTIAL');
  });

  it('undo puts the amount due back and counts the APD again', async () => {
    const res = await reapproval(first, { reapproved: false }).expect(200);
    expect(res.body).toMatchObject({
      reapproved: false,
      reportedToNc: false,
      status: 'UNPAID',
      expected: '200.000',
    });
    expect(await ncTotal()).toBe('982.180');
  });
});
