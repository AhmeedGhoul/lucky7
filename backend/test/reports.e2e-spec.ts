import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { parseDateOnly } from '../src/common/dates';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-12-31T10:00:00Z');
const OFFICE = 'LC | Overhead Costs: (Office)';
const IGV_FEE = 'LC | Direct Revenue: iGV Partner Fee';
const IGV_REFUNDS =
  'LC | Direct Revenue: iGV Refunds & Returns (contra account)';

type Body = Record<string, unknown>;
interface Section {
  total: string;
  groups: {
    name: string;
    total: string;
    accounts: { id: string; name: string; amount: string }[];
  }[];
}
interface Report {
  range: { from: string; to: string; label: string };
  revenue: Section;
  contraRevenue: Section;
  netRevenue: string;
  costs: Record<string, Section & { label: string }>;
  totalExpenses: string;
  net: string;
  result: string;
}

/**
 * P&L endpoints (spec §9.1). Each test uses its own month so its numbers are isolated:
 * no other test file posts in 2025.
 */
describe('P&L report (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const postOk = async (
    path: string,
    body: Body,
    user: TestUser = vp,
    status = 201,
  ) =>
    (await http().post(path).set(user.auth).send(body).expect(status))
      .body as Body;
  const pnl = async (query: string, user: TestUser = vp) =>
    (await http().get(`/reports/pnl?${query}`).set(user.auth).expect(200))
      .body as Report;

  async function book(body: Body) {
    const counterparty = await data.other();
    const people =
      body.type === 'INCOME'
        ? { payerId: counterparty.id }
        : { payeeId: counterparty.id };
    return postOk('/transactions', {
      status: 'DONE',
      paymentSource: 'BANK_1',
      ...people,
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
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    for (const l of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
      await data.fund(vp, l);
  });

  afterAll(async () => {
    await app.close();
  });

  it('month report: groups, contra separately, each cost group, net result', async () => {
    await book({
      type: 'INCOME',
      amount: '500',
      accountId: acc[IGV_FEE],
      date: '2025-03-05',
    });
    await book({
      type: 'INCOME',
      amount: '40',
      accountId: acc[IGV_REFUNDS],
      date: '2025-03-06',
    }); // refund
    await book({
      type: 'EXPENSE',
      amount: '120',
      accountId: acc[OFFICE],
      date: '2025-03-07',
    });
    await book({
      type: 'EXPENSE',
      amount: '3.5',
      accountId: acc['LC | Bank Fees'],
      date: '2025-03-08',
    });

    const r = await pnl('period=month&month=2025-03');
    expect(r.range).toEqual({
      from: '2025-03-01',
      to: '2025-03-31',
      label: 'March 2025',
    });
    expect(r.revenue.total).toBe('500.000'); // gross revenue: the refund is NOT subtracted here
    expect(r.revenue.groups).toEqual([
      expect.objectContaining({
        name: 'LC | Direct Revenue',
        total: '500.000',
      }),
    ]);
    expect(r.contraRevenue.total).toBe('40.000');
    expect(r.netRevenue).toBe('460.000');
    expect(r.costs.OVERHEAD).toMatchObject({
      label: 'Overhead',
      total: '120.000',
    });
    expect(r.costs.OVERHEAD.groups[0]).toMatchObject({
      name: 'LC | Overhead Costs',
      total: '120.000',
    });
    expect(r.costs.EXPENSE.groups).toEqual([
      expect.objectContaining({ name: 'LC | Bank Fees', total: '3.500' }),
    ]);
    expect(r.totalExpenses).toBe('123.500');
    expect(r.net).toBe('336.500');
    expect(r.result).toBe('SURPLUS');

    // Independent check: net = credits − debits of every P&L-account line in the range, summed in SQL.
    const [{ net }] = await prisma.$queryRaw<{ net: Prisma.Decimal }[]>(
      Prisma.sql`SELECT coalesce(sum(l.credit - l.debit), 0) AS net
        FROM journal_lines l
        JOIN journal_entries e ON e.id = l."entryId"
        JOIN chart_of_accounts a ON a.id = l."accountId"
        WHERE a.classification NOT IN ('ASSET_CASH', 'CONTROL')
          AND e."entryDate" BETWEEN ${parseDateOnly('2025-03-01')} AND ${parseDateOnly('2025-03-31')}`,
    );
    expect(new Prisma.Decimal(net).toFixed(3)).toBe(r.net);
  });

  it('never shows treasury or control accounts, and excludes transfers, loans, drafts and pending', async () => {
    await book({
      type: 'EXPENSE',
      amount: '10',
      accountId: acc[OFFICE],
      date: '2025-04-02',
    });
    await postOk('/transactions', {
      type: 'EXPENSE',
      amount: '999',
      accountId: acc[OFFICE],
      date: '2025-04-03',
    }); // draft
    await postOk('/transactions', {
      type: 'INCOME',
      amount: '888',
      accountId: acc[IGV_FEE],
      date: '2025-04-03',
      status: 'PENDING',
    });
    await postOk('/treasury/transfers', {
      fromLocation: 'BANK_1',
      toLocation: 'BANK_2',
      amount: '77',
      date: '2025-04-04',
    });
    await data.fund(vp, 'BANK_2', '66'); // a loan, dated today: outside April anyway, and never P&L

    const r = await pnl('period=month&month=2025-04');
    expect(r.totalExpenses).toBe('10.000');
    expect(r.revenue.total).toBe('0.000');
    expect(JSON.stringify(r)).not.toMatch(
      /Bank Account|Petty Cash|Internal \|/,
    );
  });

  it('year and custom ranges; deficit label', async () => {
    await book({
      type: 'EXPENSE',
      amount: '25',
      accountId: acc[OFFICE],
      date: '2025-06-30',
    });
    await book({
      type: 'EXPENSE',
      amount: '5',
      accountId: acc[OFFICE],
      date: '2025-07-01',
    });
    const june = await pnl(
      'period=custom&dateFrom=2025-06-01&dateTo=2025-06-30',
    );
    expect(june.totalExpenses).toBe('25.000');
    expect(june.result).toBe('DEFICIT');
    const year = await pnl('period=year&year=2025');
    expect(year.range).toMatchObject({ from: '2025-01-01', to: '2025-12-31' });
    const march = await pnl('period=month&month=2025-03');
    const april = await pnl('period=month&month=2025-04');
    // The year contains every month tested in this file.
    const expected =
      [march, april, june].reduce((s, m) => s + Number(m.totalExpenses), 0) + 5;
    expect(Number(year.totalExpenses)).toBeCloseTo(expected, 3);
  });

  it('drill-down: lines behind an account add up to its amount; reversals are flagged', async () => {
    const e = await book({
      type: 'EXPENSE',
      amount: '30',
      accountId: acc[OFFICE],
      date: '2025-08-10',
    });
    await book({
      type: 'EXPENSE',
      amount: '12',
      accountId: acc[OFFICE],
      date: '2025-08-11',
    });
    await postOk(
      `/transactions/${e.id as string}/reverse`,
      { reason: 'Wrong month' },
      vp,
      200,
    );

    const r = await pnl('period=custom&dateFrom=2025-08-01&dateTo=2025-12-31');
    const office = r.costs.OVERHEAD.groups[0].accounts.find(
      (a) => a.name === OFFICE,
    );
    // The reversal is dated "today" (2026-12-31), outside this range: the original 30 still counts here.
    expect(office?.amount).toBe('42.000');

    const all = (
      await http()
        .get(
          `/reports/pnl/accounts/${acc[OFFICE]}/entries?period=custom&dateFrom=2025-08-01&dateTo=2026-12-31&limit=200`,
        )
        .set(fm.auth)
        .expect(200)
    ).body as {
      total: string;
      nextCursor: string | null;
      items: {
        amount: string;
        isReversal: boolean;
        sourceType: string;
        sourceId: string;
      }[];
    };
    // One page must hold every line here, otherwise the sum below would be of a truncated list.
    expect(all.nextCursor).toBeNull();
    const sum = all.items.reduce(
      (s, i) => s.plus(i.amount),
      new Prisma.Decimal(0),
    );
    expect(all.total).toBe(sum.toFixed(3));
    const reversal = all.items.find((i) => i.isReversal && i.sourceId === e.id);
    expect(reversal).toMatchObject({
      amount: '-30.000',
      sourceType: 'FINANCIAL_EVENT',
    });

    await http()
      .get(`/reports/pnl/accounts/${acc.BANK_1}/entries`)
      .set(fm.auth)
      .expect(400);

    // Cursor pagination: walking pages of 2 gives the same lines, same order, same total.
    const base = `/reports/pnl/accounts/${acc[OFFICE]}/entries?period=custom&dateFrom=2025-08-01&dateTo=2026-12-31&limit=2`;
    const walked: unknown[] = [];
    let cursor: string | null = null;
    do {
      const page = (
        await http()
          .get(cursor ? `${base}&cursor=${cursor}` : base)
          .set(fm.auth)
          .expect(200)
      ).body as { total: string; items: unknown[]; nextCursor: string | null };
      expect(page.items.length).toBeLessThanOrEqual(2);
      expect(page.total).toBe(all.total); // total is for the whole range, on every page
      walked.push(...page.items);
      cursor = page.nextCursor;
    } while (cursor);
    expect(walked).toEqual(all.items);

    await http().get(`${base}&cursor=not-a-cursor`).set(fm.auth).expect(400);
  });

  it('includeZero lists every P&L account', async () => {
    const r = await pnl('period=month&month=2025-01&includeZero=true');
    const count = (s: Section) =>
      s.groups.reduce((n, g) => n + g.accounts.length, 0);
    const total =
      count(r.revenue) +
      count(r.contraRevenue) +
      Object.values(r.costs).reduce((n, s) => n + count(s), 0);
    expect(total).toBe(94); // every budgetable (P&L) account from Appendix A
    expect(r.result).toBe('BREAK_EVEN');
  });

  it('semester periods come from configured semesters (VP only, no overlaps)', async () => {
    const body = {
      label: 'Semester 2025 S2',
      startDate: '2025-09-01',
      endDate: '2026-01-31',
    };
    await http().post('/semesters').set(fm.auth).send(body).expect(403);
    const s = await postOk('/semesters', body, vp);
    await http()
      .post('/semesters')
      .set(vp.auth)
      .send({
        label: 'Overlapping',
        startDate: '2026-01-15',
        endDate: '2026-06-30',
      })
      .expect(409);
    await http()
      .post('/semesters')
      .set(vp.auth)
      .send({
        label: 'Backwards',
        startDate: '2027-06-01',
        endDate: '2027-01-01',
      })
      .expect(400);

    const r = await pnl(`period=semester&semesterId=${s.id as string}`);
    expect(r.range).toEqual({
      from: '2025-09-01',
      to: '2026-01-31',
      label: 'Semester 2025 S2',
    });
    const list = (await http().get('/semesters').set(fm.auth).expect(200))
      .body as Body[];
    expect(list.map((x) => x.label)).toContain('Semester 2025 S2');
  });

  it('section drill-down: every revenue account of the month, with per-account totals', async () => {
    const OGV_FEE = 'LC | Direct Revenue: oGV Program Fee';
    await book({
      type: 'INCOME',
      amount: '300',
      accountId: acc[IGV_FEE],
      date: '2025-10-03',
    });
    await book({
      type: 'INCOME',
      amount: '100',
      accountId: acc[OGV_FEE],
      date: '2025-10-04',
    });
    await book({
      type: 'EXPENSE',
      amount: '50',
      accountId: acc[OFFICE],
      date: '2025-10-05',
    });

    const res = await http()
      .get('/reports/pnl/sections/REVENUE/entries?period=month&month=2025-10')
      .set(fm.auth)
      .expect(200);
    const body = res.body as {
      total: string;
      accounts: { name: string; amount: string }[];
      items: { account: { name: string }; amount: string }[];
    };
    expect(body.total).toBe('400.000');
    expect(body.accounts).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ name: IGV_FEE, amount: '300.000' }),
        expect.objectContaining({ name: OGV_FEE, amount: '100.000' }),
      ]),
    );
    expect(body.items.map((i) => i.account.name).sort()).toEqual(
      [IGV_FEE, OGV_FEE].sort(),
    );
    // Costs are their own section; cash and control accounts are not P&L sections.
    const costs = await http()
      .get('/reports/pnl/sections/OVERHEAD/entries?period=month&month=2025-10')
      .set(vp.auth)
      .expect(200);
    expect((costs.body as { total: string }).total).toBe('50.000');
    await http()
      .get(
        '/reports/pnl/sections/ASSET_CASH/entries?period=month&month=2025-10',
      )
      .set(vp.auth)
      .expect(400);
  });

  it('the P&L shows the money in each bank and in Petty Cash at the end of the period', async () => {
    const sep = await pnl('period=month&month=2025-09');
    const oct = await pnl('period=month&month=2025-10');
    const cash = (r: Report) =>
      (
        r as unknown as {
          cash: {
            asOf: string;
            locations: Record<string, string>;
            total: string;
          };
        }
      ).cash;
    expect(cash(oct).asOf).toBe('2025-10-31');
    // October booked +300 +100 −50 on Bank 1 (previous test); nothing else moved.
    expect(
      new Prisma.Decimal(cash(oct).locations.BANK_1)
        .minus(cash(sep).locations.BANK_1)
        .toFixed(3),
    ).toBe('350.000');
    expect(cash(oct).locations.BANK_2).toBe(cash(sep).locations.BANK_2);
    expect(
      new Prisma.Decimal(cash(oct).locations.BANK_1)
        .plus(cash(oct).locations.BANK_2)
        .plus(cash(oct).locations.PETTY_CASH)
        .toFixed(3),
    ).toBe(cash(oct).total);
  });

  it('bad period parameters give clear 400s; login is required', async () => {
    await http()
      .get('/reports/pnl?period=month&month=2025-13')
      .set(fm.auth)
      .expect(400);
    await http()
      .get('/reports/pnl?period=custom&dateFrom=2025-01-01')
      .set(fm.auth)
      .expect(400);
    await http()
      .get('/reports/pnl?period=month&year=2025')
      .set(fm.auth)
      .expect(400);
    await http().get('/reports/pnl').expect(401);
  });
});
