import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { TestData, TestUser } from './helpers';

// No other e2e file posts in the first half of 2024, so the trend months are isolated.
const NOW = new Date('2024-06-15T10:00:00Z');
const OFFICE = 'LC | Overhead Costs: (Office)';
const IGV_FEE = 'LC | Direct Revenue: iGV Partner Fee';
const IGV_REFUNDS =
  'LC | Direct Revenue: iGV Refunds & Returns (contra account)';

type Body = Record<string, unknown>;
interface Dashboard {
  treasury: { locations: Record<string, string>; total: string };
  members: Record<string, string>;
  thisMonth: Record<string, unknown>;
  trend: { month: string; label: string; net: string; result: string }[];
  attention: Record<string, number | string | { count: number; total: string }>;
}

/** GET /dashboard (spec §14.1, actuals). */
describe('Dashboard (e2e)', () => {
  let app: INestApplication<App>;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const dashboard = async (user: TestUser = fm) =>
    (await http().get('/dashboard').set(user.auth).expect(200))
      .body as Dashboard;
  const book = async (body: Body) => {
    const other = await data.other();
    const people =
      body.type === 'INCOME' ? { payerId: other.id } : { payeeId: other.id };
    return (
      await http()
        .post('/transactions')
        .set(fm.auth)
        .send({ paymentSource: 'BANK_1', ...people, ...body })
        .expect(201)
    ).body as { id: string };
  };

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    for (const l of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
      await data.fund(fm, l);
  });

  afterAll(async () => {
    await app.close();
  });

  it('needs authentication and is open to both roles', async () => {
    await http().get('/dashboard').expect(401);
    await dashboard(vp);
    await dashboard(fm);
  });

  it('keeps treasury and member balances separate', async () => {
    const d = await dashboard();
    const sum = Object.values(d.treasury.locations).reduce(
      (s, v) => s.plus(v),
      new Prisma.Decimal(0),
    );
    expect(Object.keys(d.treasury.locations).sort()).toEqual([
      'BANK_1',
      'BANK_2',
      'PETTY_CASH',
    ]);
    expect(d.treasury.total).toBe(sum.toFixed(3));
    expect(Object.keys(d.members).sort()).toEqual([
      'memberAdvances',
      'memberHeldFunds',
      'owedToMembers',
    ]);
    // Same numbers as the treasury endpoint.
    const b = (await http().get('/treasury/balances').set(fm.auth).expect(200))
      .body as Record<string, unknown>;
    expect(d.treasury.total).toBe(b.treasuryTotal);
    expect(d.members.memberHeldFunds).toBe(b.memberHeldFunds);
    expect(d.members.owedToMembers).toBe(b.owedToMembers);
  });

  it('this month and the 6-month trend match the P&L report; drafts and pending never count', async () => {
    await book({
      type: 'INCOME',
      status: 'DONE',
      amount: '300',
      accountId: acc[IGV_FEE],
      date: '2024-06-02',
    });
    await book({
      type: 'INCOME',
      status: 'DONE',
      amount: '20',
      accountId: acc[IGV_REFUNDS],
      date: '2024-06-03',
    });
    await book({
      type: 'EXPENSE',
      status: 'DONE',
      amount: '80.250',
      accountId: acc[OFFICE],
      date: '2024-06-04',
    });
    await book({
      type: 'EXPENSE',
      status: 'DONE',
      amount: '500',
      accountId: acc[OFFICE],
      date: '2024-02-10',
    });
    // Never posted, never counted.
    await book({
      type: 'INCOME',
      status: 'DRAFT',
      amount: '999',
      accountId: acc[IGV_FEE],
      date: '2024-06-05',
    });
    await book({
      type: 'EXPENSE',
      status: 'PENDING',
      amount: '777',
      accountId: acc[OFFICE],
      date: '2024-06-06',
    });

    const d = await dashboard();
    expect(d.thisMonth).toMatchObject({
      month: '2024-06',
      income: '280.000', // net revenue: gross 300 − contra 20
      expenses: '80.250',
      net: '199.750',
      result: 'SURPLUS',
    });
    expect(d.trend.map((t) => t.month)).toEqual([
      '2024-01',
      '2024-02',
      '2024-03',
      '2024-04',
      '2024-05',
      '2024-06',
    ]);
    for (const t of d.trend) {
      const r = (
        await http()
          .get(`/reports/pnl?period=month&month=${t.month}`)
          .set(fm.auth)
          .expect(200)
      ).body as { net: string; range: { label: string } };
      expect(t.net).toBe(r.net);
      expect(t.label).toBe(r.range.label);
    }
    expect(d.trend[1]).toMatchObject({ net: '-500.000', result: 'DEFICIT' });
  });

  it('counts Draft and Pending transactions dated more than 7 days ago only', async () => {
    const before = (await dashboard()).attention;
    expect(before.staleUntil).toBe('2024-06-07'); // NOW is 2024-06-15
    const draft = (date: string, status = 'DRAFT') =>
      book({
        type: 'EXPENSE',
        status,
        amount: '5',
        accountId: acc[OFFICE],
        date,
      });
    await draft('2024-06-07'); // 8 days old: stale
    await draft('2024-06-08'); // exactly 7 days old: not yet
    await draft('2024-06-01', 'PENDING'); // stale
    await draft('2024-06-14', 'PENDING'); // fresh
    const after = (await dashboard()).attention;
    expect(after.staleDrafts).toBe((before.staleDrafts as number) + 1);
    expect(after.stalePending).toBe((before.stalePending as number) + 1);
    expect(after.staleDays).toBe(7);
  });
});
