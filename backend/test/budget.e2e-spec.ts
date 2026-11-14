import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import ExcelJS from 'exceljs';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

// Term 2019.20: no other suite uses 2019, and "today" is in the middle of its first semester.
const NOW = new Date('2019-04-15T10:00:00Z');
const IGV = 'LC | Direct Revenue: iGV Partner Fee';
const OGV = 'LC | Direct Revenue: oGV Program Fee';
const OFFICE = 'LC | Overhead Costs: (Office)';
const FIXED = 'LC | Entity Affiliation Fee Costs: Fixed Payment';

type Body = Record<string, unknown>;
interface Line {
  accountId: string;
  name: string;
  amounts: Record<string, string>;
}
interface Report {
  semester: { id: string; label: string };
  totals: Record<
    string,
    { planned: string; plannedToDate: string; actual: string }
  >;
  accounts: { name: string; planned: string; actual: string; status: string }[];
  advice: { kind: string; tone: string; title: string }[];
}

/** An Excel file laid out like the AIESEC budget template. */
async function templateXlsx(rows: (string | number | null)[][]) {
  const wb = new ExcelJS.Workbook();
  const ws = wb.addWorksheet('Sheet1');
  ws.addRow([
    'GFB Code',
    'Input Budgeted Data in the Table',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
  ]);
  for (const r of rows) ws.addRow(r);
  ws.addRow([null, 'LC Revenue', 1, 1, 1, 1, 1, 1, 1]);
  return Buffer.from(await wb.xlsx.writeBuffer());
}

/** Semester budget (spec §10, §18 row 30; V25). */
describe('Semester budget (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;
  let semesterId: string;
  let lines: Line[];
  const http = () => request(app.getHttpServer());
  const report = async (user = vp) =>
    (await http().get(`/budgets/${semesterId}`).set(user.auth).expect(200))
      .body as Report;
  const row = (r: Report, name: string) =>
    r.accounts.find((a) => a.name === name)!;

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
    await data.fund(vp, 'BANK_1');
  });

  afterAll(async () => {
    await app.close();
  });

  it('preview: reads the Excel template, months of the term, unknown and total rows; saves nothing', async () => {
    const file = await templateXlsx([
      ['7001-EX-RV-LC', IGV, 2100, 700, 3500, 1750, 5950, 22750, 7000],
      ['7006-EX-RV-LC', `${OGV} `, 6000, 7400, 7400, 5000, 600, 600, 600],
      [
        '8207-IN-CO-LC',
        FIXED,
        798.18,
        798.18,
        798.18,
        798.18,
        798.18,
        798.18,
        798.18,
      ],
      ['8002-FN-CO-LC', 'LC | Taxes', 0, 0, 0, 0, 0, 0, 0],
      ['9999', 'LC | Not an account', 5, 0, 0, 0, 0, 0, 0],
    ]);
    const res = await http()
      .post('/budgets/preview?term=2019')
      .set(fm.auth)
      .attach('file', file, 'Semester 1 budget.xlsx')
      .expect(200);
    const body = res.body as Body & {
      lines: Line[];
      months: string[];
      totals: Body[];
    };
    expect(body.months).toEqual([
      '2019-02',
      '2019-03',
      '2019-04',
      '2019-05',
      '2019-06',
      '2019-07',
      '2019-08',
    ]);
    expect(body.lines.map((l) => l.name)).toEqual([
      IGV,
      OGV,
      FIXED,
      'LC | Taxes',
    ]);
    expect(body.unmatched).toEqual([{ row: 6, name: 'LC | Not an account' }]);
    expect(body.warnings).toEqual([
      '1 row(s) did not match an account of the app and will not be imported.',
    ]);
    expect(body.ignored).toEqual(['LC Revenue']);
    expect(body.suggestedSemester).toEqual({
      label: 'Semester 1 2019.20',
      startDate: '2019-02-01',
      endDate: '2019-08-31',
    });
    expect(body.existingSemester).toBeNull();
    expect(body.totals[0]).toEqual({
      month: '2019-02',
      revenue: '8100.000',
      costs: '798.180',
      net: '7301.820',
    });
    // Nothing saved: no budget for this semester's dates.
    expect(
      await prisma.budget.count({
        where: { semester: { label: 'Semester 1 2019.20' } },
      }),
    ).toBe(0);
    lines = body.lines;
  });

  it('save: creates the semester and the budget; a budget never posts', async () => {
    const entries = await prisma.journalEntry.count();
    const created = await prisma.auditLog.count({
      where: { action: 'budget.created' },
    });
    const res = await http()
      .post('/budgets')
      .set(fm.auth) // a budget is not money: no approval needed
      .send({
        newSemester: {
          label: 'Semester 1 2019.20',
          startDate: '2019-02-01',
          endDate: '2019-08-31',
        },
        sourceFileName: 'Semester 1 budget.xlsx',
        lines: lines.flatMap((l) =>
          Object.entries(l.amounts).map(([month, amount]) => ({
            accountId: l.accountId,
            month,
            amount,
          })),
        ),
      })
      .expect(201);
    const r = res.body as Report;
    semesterId = r.semester.id;
    expect(r.semester.label).toBe('Semester 1 2019.20');
    expect(r.totals.revenue.planned).toBe('71350.000'); // iGV 43 750 + oGV 27 600
    // Zero cells are accepted and simply not stored (0 = nothing planned).
    expect(await prisma.budgetLine.count({ where: { amount: 0 } })).toBe(0);
    expect(row(r, FIXED).planned).toBe('5587.260');
    expect(await prisma.journalEntry.count()).toBe(entries);
    expect(
      await prisma.auditLog.count({ where: { action: 'budget.created' } }),
    ).toBe(created + 1);
  });

  it('budget vs actual: actuals come from Done records only; advice in plain words', async () => {
    const payer = await data.other('Budget Payer');
    const post = (body: Body) =>
      http()
        .post('/transactions')
        .set(vp.auth)
        .send({ paymentSource: 'BANK_1', ...body })
        .expect(201);
    await post({
      type: 'INCOME',
      status: 'DONE',
      amount: '300',
      accountId: acc[IGV],
      date: '2019-02-10',
      payerId: payer.id,
    });
    await post({
      type: 'EXPENSE',
      status: 'DONE',
      amount: '120',
      accountId: acc[OFFICE],
      date: '2019-03-05',
      payeeId: payer.id,
    });
    await post({
      type: 'INCOME',
      status: 'DRAFT',
      amount: '9999',
      accountId: acc[IGV],
      date: '2019-03-06',
      payerId: payer.id,
    });

    const r = await report();
    expect(row(r, IGV)).toMatchObject({
      planned: '43750.000',
      actual: '300.000',
      status: 'BEHIND',
    });
    expect(row(r, OFFICE)).toMatchObject({
      planned: '0.000',
      actual: '120.000',
      status: 'UNPLANNED',
    });
    const kinds = r.advice.map((a) => a.kind);
    expect(kinds).toEqual(
      expect.arrayContaining([
        'BUDGET_REVENUE_BEHIND',
        'BUDGET_UNPLANNED',
        'BUDGET_REVENUE_LOW',
      ]),
    );
    expect(r.advice.find((a) => a.kind === 'BUDGET_UNPLANNED')!.title).toBe(
      'Spent with no budget: Overhead Costs: (Office)',
    );
    // The budget's actuals are exactly the P&L of the same semester.
    const pnl = (
      await http()
        .get(`/reports/pnl?period=semester&semesterId=${semesterId}`)
        .set(vp.auth)
        .expect(200)
    ).body as { netRevenue: string; totalExpenses: string };
    expect(r.totals.revenue.actual).toBe(pnl.netRevenue);
    expect(r.totals.costs.actual).toBe(pnl.totalExpenses);
    // Viewers read it too.
    await report(viewer);
  });

  it('one month only: the plan and actuals of that month, not the whole semester', async () => {
    const feb = (
      await http()
        .get(`/budgets/${semesterId}?month=2019-02`)
        .set(vp.auth)
        .expect(200)
    ).body as Report & {
      months: string[];
      semesterMonths: string[];
      month: string;
    };
    expect(feb.month).toBe('2019-02');
    expect(feb.months).toEqual(['2019-02']);
    expect(feb.semesterMonths).toHaveLength(7);
    // iGV: 2 100 planned for February alone (43 750 for the semester); 300 received in February.
    expect(row(feb, IGV)).toMatchObject({
      planned: '2100.000',
      actual: '300.000',
    });
    // The office cost was in March: February shows no office line at all.
    expect(feb.accounts.find((a) => a.name === OFFICE)).toBeUndefined();
    const mar = (
      await http()
        .get(`/budgets/${semesterId}?month=2019-03`)
        .set(vp.auth)
        .expect(200)
    ).body as Report;
    expect(row(mar, OFFICE)).toMatchObject({
      actual: '120.000',
      status: 'UNPLANNED',
    });
    // The months add up to the semester.
    const all = await report();
    expect(
      new Prisma.Decimal(feb.totals.revenue.actual)
        .plus(mar.totals.revenue.actual)
        .toFixed(3),
    ).toBe(all.totals.revenue.actual);
    await http()
      .get(`/budgets/${semesterId}?month=2019-12`)
      .set(vp.auth)
      .expect(400);
  });

  it('edit one amount: kept in the history with who, when and why', async () => {
    const res = await http()
      .patch(`/budgets/${semesterId}/lines`)
      .set(vp.auth)
      .send({
        accountId: acc[OFFICE],
        month: '2019-03',
        amount: '500',
        reason: 'New office printer',
      })
      .expect(200);
    expect(row(res.body as Report, OFFICE)).toMatchObject({
      planned: '500.000',
      status: 'ON_TRACK',
    });
    const history = (
      await http()
        .get(`/budgets/${semesterId}/history?accountId=${acc[OFFICE]}`)
        .set(vp.auth)
        .expect(200)
    ).body as Body[];
    expect(history[0]).toMatchObject({
      month: '2019-03',
      oldAmount: '0.000',
      newAmount: '500.000',
      reason: 'New office printer',
      source: 'EDIT',
    });
  });

  it('import again: replaces the budget, every changed amount in the history', async () => {
    await http()
      .post('/budgets')
      .set(vp.auth)
      .send({
        semesterId,
        sourceFileName: 'v2.xlsx',
        lines: [{ accountId: acc[IGV], month: '2019-02', amount: '2500' }],
      })
      .expect(201);
    const r = await report();
    expect(row(r, IGV).planned).toBe('2500.000');
    expect(r.accounts.find((a) => a.name === FIXED)).toBeUndefined(); // no plan, no actual
    const history = (
      await http()
        .get(`/budgets/${semesterId}/history`)
        .set(vp.auth)
        .expect(200)
    ).body as {
      source: string;
    }[];
    expect(history.filter((h) => h.source === 'IMPORT').length).toBeGreaterThan(
      10,
    );
  });

  it('the current budget is on Home and its warnings are notifications', async () => {
    const dash = (await http().get('/dashboard').set(vp.auth).expect(200))
      .body as {
      budget: { semester: string; warnings: number };
    };
    expect(dash.budget).toMatchObject({ semester: 'Semester 1 2019.20' });
    expect(dash.budget.warnings).toBeGreaterThan(0);
    const notes = (await http().get('/notifications').set(vp.auth).expect(200))
      .body as {
      items: { kind: string; target: Body }[];
    };
    expect(
      notes.items.filter((n) => n.target.screen === 'budget').length,
    ).toBeGreaterThan(0);
  });

  it('refused: viewers write nothing; months outside the semester; non-P&L accounts; not a budget file', async () => {
    await http()
      .patch(`/budgets/${semesterId}/lines`)
      .set(viewer.auth)
      .send({ accountId: acc[IGV], month: '2019-03', amount: '1' })
      .expect(403);
    await http()
      .patch(`/budgets/${semesterId}/lines`)
      .set(vp.auth)
      .send({ accountId: acc[IGV], month: '2019-10', amount: '1' })
      .expect(400);
    await http()
      .patch(`/budgets/${semesterId}/lines`)
      .set(vp.auth)
      .send({ accountId: acc.BANK_1, month: '2019-03', amount: '1' })
      .expect(400);
    await http()
      .patch(`/budgets/${semesterId}/lines`)
      .set(vp.auth)
      .send({ accountId: acc[IGV], month: '2019-03', amount: '-5' })
      .expect(400);
    await http()
      .post('/budgets/preview')
      .set(vp.auth)
      .attach('file', Buffer.from('hello'), 'notes.txt')
      .expect(400);
  });

  it('choosing Semester 2 for a file that starts in February: allowed, with a plain warning', async () => {
    const file = await templateXlsx([[null, IGV, 1, 1, 1, 1, 1, 1, 1]]);
    const res = await http()
      .post('/budgets/preview?term=2019&semester=2')
      .set(vp.auth)
      .attach('file', file, 'b.xlsx')
      .expect(200);
    const body = res.body as { suggestedSemester: Body; warnings: string[] };
    expect(body.suggestedSemester.label).toBe('Semester 2 2019.20');
    expect(body.warnings[0]).toContain('usually Semester 1');
    const list = (await http().get('/budgets').set(vp.auth).expect(200))
      .body as {
      label: string;
      semesterNumber: number;
    }[];
    expect(
      list.find((x) => x.label === 'Semester 1 2019.20')!.semesterNumber,
    ).toBe(1);
  });

  it('a term is 1 February to 31 January in the P&L', async () => {
    const res = await http()
      .get('/reports/pnl?period=term&year=2019')
      .set(vp.auth)
      .expect(200);
    expect((res.body as { range: Body }).range).toEqual({
      from: '2019-02-01',
      to: '2020-01-31',
      label: 'Term 2019.20',
    });
  });
});
