import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { pnlTotals, TestData, TestUser } from './helpers';

const NOW = new Date('2026-11-13T10:00:00Z');
type Body = Record<string, unknown>;

/** Spec §12 To-Do list, §14.3 notifications and the statistics screen. */
describe('To-Do, notifications and statistics (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;
  const http = () => request(app.getHttpServer());
  const create = (body: Body, user: TestUser) =>
    http().post('/todos').set(user.auth).send(body);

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
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    viewer = await data.user(Role.VIEWER);
  });

  afterAll(async () => {
    await app.close();
  });

  it('a new item defaults to To Do, Medium, and the logged-in user; it is audited', async () => {
    const res = await create({ title: '  Buy printer paper ' }, fm).expect(201);
    expect(res.body).toMatchObject({
      title: 'Buy printer paper',
      status: 'TODO',
      priority: 'MEDIUM',
      responsibleUser: { id: fm.id },
      dueDate: null,
      expectedAmount: null,
      overdue: false,
    });
    expect(
      await prisma.auditLog.count({
        where: {
          action: 'todo.created',
          entityId: (res.body as Body).id as string,
        },
      }),
    ).toBe(1);
  });

  it('only VP Finance can give an item to someone else', async () => {
    await create(
      { title: 'Ask the bank', responsibleUserId: vp.id },
      fm,
    ).expect(403);
    const res = await create(
      { title: 'Collect from Sami', responsibleUserId: fm.id },
      vp,
    ).expect(201);
    expect(res.body).toMatchObject({ responsibleUser: { id: fm.id } });
    const id = (res.body as Body).id as string;
    await http()
      .patch(`/todos/${id}`)
      .set(fm.auth)
      .send({ responsibleUserId: vp.id })
      .expect(403);
  });

  it('Complete To-Do item → status changes; no transaction or P&L posting', async () => {
    const office = acc['LC | Overhead Costs: (Office)'];
    const res = await create(
      {
        title: 'Buy chairs',
        expectedAmount: '450.500',
        suggestedAccountId: office,
        dueDate: '2026-11-20',
      },
      vp,
    ).expect(201);
    const id = (res.body as Body).id as string;
    const entries = await prisma.journalEntry.count();
    const events = await prisma.financialEvent.count();
    const before = await pnlTotals(app);

    const done = await http()
      .patch(`/todos/${id}`)
      .set(vp.auth)
      .send({ status: 'DONE' })
      .expect(200);
    expect(done.body).toMatchObject({
      status: 'DONE',
      expectedAmount: '450.500',
    });
    expect((done.body as Body).completedAt).not.toBeNull();

    expect(await prisma.journalEntry.count()).toBe(entries);
    expect(await prisma.financialEvent.count()).toBe(events);
    expect((await pnlTotals(app)).net.toFixed(3)).toBe(before.net.toFixed(3));

    const reopened = await http()
      .patch(`/todos/${id}`)
      .set(vp.auth)
      .send({ status: 'TODO' })
      .expect(200);
    expect((reopened.body as Body).completedAt).toBeNull();
  });

  it('the suggested account must be an income or expense account, never a bank', async () => {
    await create({ title: 'x', suggestedAccountId: acc.BANK_1 }, vp).expect(
      400,
    );
  });

  it('list: open first, soonest due first; "mine" filter; late items flagged', async () => {
    await create(
      { title: 'Late one', dueDate: '2026-11-01', priority: 'HIGH' },
      fm,
    ).expect(201);
    await create({ title: 'Today one', dueDate: '2026-11-13' }, fm).expect(201);
    const res = await http()
      .get('/todos?mine=true&status=TODO,IN_PROGRESS')
      .set(fm.auth)
      .expect(200);
    const items = (res.body as { items: Body[] }).items;
    expect(items.every((t) => (t.responsibleUser as Body).id === fm.id)).toBe(
      true,
    );
    expect(items[0]).toMatchObject({ title: 'Late one', overdue: true });
    expect(items[1]).toMatchObject({ title: 'Today one', dueToday: true });
  });

  it('viewers read but never write; only VP Finance or the writer can delete', async () => {
    await http().get('/todos').set(viewer.auth).expect(200);
    await create({ title: 'nope' }, viewer).expect(403);
    const mine = await create({ title: 'VP note' }, vp).expect(201);
    const id = (mine.body as Body).id as string;
    await http().delete(`/todos/${id}`).set(fm.auth).expect(403);
    await http().delete(`/todos/${id}`).set(vp.auth).expect(204);
    expect(
      await prisma.auditLog.count({
        where: { action: 'todo.deleted', entityId: id },
      }),
    ).toBe(1);
  });

  it('notifications: the Finance Manager sees their late and due-today To-Dos', async () => {
    const res = await http().get('/notifications').set(fm.auth).expect(200);
    const kinds = (res.body as { items: { kind: string }[] }).items.map(
      (n) => n.kind,
    );
    expect(kinds).toEqual(
      expect.arrayContaining(['TODO_OVERDUE', 'TODO_TODAY']),
    );
    expect(kinds).not.toContain('APPROVALS_WAITING');
  });

  it('notifications: VP Finance sees what waits for approval; the National Committee month to pay', async () => {
    await data.fund(vp, 'BANK_1');
    await http()
      .post('/treasury/transfers')
      .set(fm.auth)
      .send({ fromLocation: 'BANK_1', toLocation: 'BANK_2', amount: '10' })
      .expect(201);
    const res = await http().get('/notifications').set(vp.auth).expect(200);
    const items = (res.body as { items: { kind: string; id: string }[] }).items;
    expect(items.map((n) => n.kind)).toContain('APPROVALS_WAITING');
    // October 2026 is payable by 30 November: within the reminder window? No (17 days) → no NC_DUE yet.
    expect(items.some((n) => n.id === 'nc-due-2026-10')).toBe(false);
  });

  it('dashboard: open To-Dos of the logged-in user and what the National Committee is owed', async () => {
    const res = await http().get('/dashboard').set(fm.auth).expect(200);
    const d = res.body as { todos: Body; nationalCommittee: Body[] };
    expect(d.todos).toMatchObject({ overdue: 1, dueToday: 1 });
    expect(d.nationalCommittee.map((m) => m.month)).toEqual(
      expect.arrayContaining(['2026-10', '2026-11']),
    );
  });

  it('statistics: one row per month with income, expenses, APDs and realizations', async () => {
    const res = await http()
      .get('/statistics?months=6')
      .set(viewer.auth)
      .expect(200);
    const s = res.body as {
      monthly: Body[];
      averages: Body;
      topExpenses: unknown[];
    };
    expect(s.monthly.map((m) => m.month)).toEqual([
      '2026-06',
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
    ]);
    expect(Object.keys(s.monthly[0]).sort()).toEqual([
      'apds',
      'expenses',
      'income',
      'label',
      'month',
      'net',
      'realizations',
    ]);
    expect(s.averages).toHaveProperty('net');
    await http().get('/statistics?months=2').set(vp.auth).expect(400);
  });

  it('statistics match the P&L: every month, and the totals of the period', async () => {
    const s = (
      await http().get('/statistics?months=6').set(vp.auth).expect(200)
    ).body as {
      monthly: {
        month: string;
        income: string;
        expenses: string;
        net: string;
      }[];
      totals: { income: string; expenses: string; net: string };
    };
    let income = new Prisma.Decimal(0);
    let expenses = new Prisma.Decimal(0);
    for (const m of s.monthly) {
      const pnl = (
        await http()
          .get(`/reports/pnl?period=month&month=${m.month}`)
          .set(vp.auth)
          .expect(200)
      ).body as { netRevenue: string; totalExpenses: string; net: string };
      expect([m.income, m.expenses, m.net]).toEqual([
        pnl.netRevenue,
        pnl.totalExpenses,
        pnl.net,
      ]);
      income = income.plus(m.income);
      expenses = expenses.plus(m.expenses);
    }
    expect(s.totals.income).toBe(income.toFixed(3));
    expect(s.totals.expenses).toBe(expenses.toFixed(3));
  });
});
