import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import {
  ExchangeCategory,
  ExchangeDirection,
  ExchangeDuration,
  Prisma,
  Role,
} from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { pnlTotals, TestData, TestUser } from './helpers';

const NOW = new Date('2026-11-13T10:00:00Z');
const FIXED = 'LC | Entity Affiliation Fee Costs: Fixed Payment';
const OGV_ROYALTY = 'LC | Entity Affiliation Fee Costs: oGV Royalty';

type Body = Record<string, unknown>;

/** Spec §8: National Committee calculation (never posts) and payments (post once). */
describe('National Committee (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;
  const http = () => request(app.getHttpServer());

  /** A synced participant: OGX counts in its approval month, ICX in its realization month. */
  async function participant(
    category: ExchangeCategory,
    day: string,
    duration: ExchangeDuration | null = null,
  ) {
    const direction: ExchangeDirection = category.startsWith('O')
      ? 'OGX'
      : 'ICX';
    const at = new Date(`${day}T10:00:00Z`);
    await prisma.exchangeParticipant.create({
      data: {
        applicationId: `nc-${randomUUID()}`,
        gisPersonId: 'p',
        fullName: `NC ${category}`,
        direction,
        category,
        duration,
        gisStatus: direction === 'OGX' ? 'approved' : 'realized',
        dateApproved: direction === 'OGX' ? at : null,
        dateRealized: direction === 'ICX' ? at : null,
        raw: {},
        lastSeenAt: NOW,
        collection: { create: { expectedAmount: '200' } },
      },
    });
  }

  const bank1 = async () =>
    (
      (await http().get('/treasury/balances').set(vp.auth).expect(200))
        .body as { locations: Record<string, string> }
    ).locations.BANK_1;
  const month = async (m: string, user = vp) =>
    (await http().get(`/national-committee/${m}`).set(user.auth).expect(200))
      .body as Body & {
      lines: Body[];
      payments: { id: string; reversedAt: string | null }[];
      pendingApprovals: { id: string }[];
    };
  const pay = (m: string, body: Body, user = vp) =>
    http().post(`/national-committee/${m}/payments`).set(user.auth).send(body);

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

    // June 2026 = the spec Appendix B example (the acceptance suite uses January to May).
    for (const c of [
      'OGV',
      'OGV',
      'IGV',
      'IGV',
      'IGV',
      'IGTA',
      'IGTA',
      'IGTE',
    ] as const)
      await participant(c, '2026-06-10');
    await participant('OGTA', '2026-06-11', 'SHORT');
    await participant('OGTE', '2026-06-12', 'MID');
    await participant('OGTE', '2026-06-30', 'MID');
    // Tunis time: 23:30 UTC on 31 May is already 1 June in Tunis, so it counts in June.
    await prisma.exchangeParticipant.create({
      data: {
        applicationId: `nc-${randomUUID()}`,
        gisPersonId: 'p',
        fullName: 'NC late night',
        direction: 'OGX',
        category: 'OGV',
        gisStatus: 'approved',
        dateApproved: new Date('2026-05-31T23:30:00Z'),
        raw: {},
        lastSeenAt: NOW,
      },
    });
  });

  afterAll(async () => {
    await app.close();
  });

  it('calculating a month: fixed + APD + realizations, counts × rates; nothing posts', async () => {
    const entries = await prisma.journalEntry.count();
    const before = await pnlTotals(app);
    const res = await http()
      .post('/national-committee/2026-06/calculate')
      .set(fm.auth)
      .expect(200);
    const body = res.body as Body & { lines: Body[] };
    // Appendix B 1,447.18 + the late-night oGV (67) that is June in Tunis.
    expect(body).toMatchObject({
      month: '2026-06',
      calculated: true,
      total: '1514.180',
      paid: '0.000',
      outstanding: '1514.180',
      status: 'UNPAID',
      dueDate: '2026-07-31',
    });
    expect(
      body.lines.map(
        (l) => `${String(l.component)} ${String(l.count)}×${String(l.rate)}`,
      ),
    ).toEqual([
      'FIXED 1×798.180',
      'OGV 3×67.000',
      'OGTA 1×80.000',
      'OGTE 2×90.000',
      'IGV 3×50.000',
      'IGTA 2×35.000',
      'IGTE 1×35.000',
    ]);
    expect(await prisma.journalEntry.count()).toBe(entries);
    const after = await pnlTotals(app);
    expect(after.expenses.toFixed(3)).toBe(before.expenses.toFixed(3));
    expect(
      await prisma.auditLog.count({
        where: { action: 'nc_payable.calculated' },
      }),
    ).toBeGreaterThan(0);
  });

  it('the fixed component is generated once: recalculating keeps one payable and one fixed line', async () => {
    await http()
      .post('/national-committee/2026-06/calculate')
      .set(vp.auth)
      .expect(200);
    const payables = await prisma.ncPayable.findMany({
      where: { month: new Date('2026-06-01') },
      include: { lines: true },
    });
    expect(payables).toHaveLength(1);
    expect(
      payables[0].lines.filter((l) => l.component === 'FIXED'),
    ).toHaveLength(1);
  });

  it('a part payment posts once: expense up, Bank 1 down, fixed component paid first', async () => {
    const before = await pnlTotals(app);
    const bankBefore = await bank1();
    const res = await pay('2026-06', {
      amount: '900',
      location: 'BANK_1',
      date: '2026-07-05',
      description: 'Virement',
    }).expect(201);
    expect(res.body).toMatchObject({
      status: 'PARTIAL',
      paid: '900.000',
      outstanding: '614.180',
    });

    const after = await pnlTotals(app);
    expect(after.expenses.minus(before.expenses).toFixed(3)).toBe('900.000');
    expect(new Prisma.Decimal(await bank1()).minus(bankBefore).toFixed(3)).toBe(
      '-900.000',
    );

    const payment = (res.body as { payments: { id: string }[] }).payments[0];
    const entry = await prisma.journalEntry.findFirstOrThrow({
      where: { sourceType: 'NC_PAYMENT', sourceId: payment.id },
      include: { lines: true },
    });
    const debit = entry.lines.reduce(
      (s, l) => s.plus(l.debit),
      new Prisma.Decimal(0),
    );
    const credit = entry.lines.reduce(
      (s, l) => s.plus(l.credit),
      new Prisma.Decimal(0),
    );
    expect(debit.toFixed(3)).toBe(credit.toFixed(3));
    const by = (id: string) => entry.lines.find((l) => l.accountId === id);
    expect(by(acc[FIXED])?.debit.toFixed(3)).toBe('798.180');
    expect(by(acc[OGV_ROYALTY])?.debit.toFixed(3)).toBe('101.820');
    expect(by(acc.BANK_1)?.credit.toFixed(3)).toBe('900.000');
  });

  it('never more than what is owed; recalculating below the paid amount is refused', async () => {
    await pay('2026-06', { amount: '614.181', location: 'BANK_1' }).expect(400);
    // Pretend GIS dropped everyone: the new total (798.18) would be below 900 paid.
    await prisma.exchangeParticipant.updateMany({
      where: {
        fullName: { startsWith: 'NC ' },
        dateApproved: {
          gte: new Date('2026-06-01'),
          lt: new Date('2026-07-01'),
        },
      },
      data: { dateApproved: new Date('2025-01-01T10:00:00Z') },
    });
    await prisma.exchangeParticipant.updateMany({
      where: {
        fullName: { startsWith: 'NC ' },
        dateRealized: {
          gte: new Date('2026-06-01'),
          lt: new Date('2026-07-01'),
        },
      },
      data: { dateRealized: new Date('2025-01-01T10:00:00Z') },
    });
    await http()
      .post('/national-committee/2026-06/calculate')
      .set(vp.auth)
      .expect(409);
    expect((await month('2026-06')).changedSinceCalculation).toBe(true);
  });

  it('paying the rest makes the month PAID; a reversal re-opens it and undoes the expense once', async () => {
    const res = await pay('2026-06', {
      amount: '614.180',
      location: 'BANK_1',
    }).expect(201);
    expect(res.body).toMatchObject({ status: 'PAID', outstanding: '0.000' });

    const before = await pnlTotals(app);
    const last = (res.body as { payments: { id: string }[] }).payments[1];
    const rev = await http()
      .post(`/national-committee/payments/${last.id}/reverse`)
      .set(vp.auth)
      .send({ reason: 'Wrong amount' })
      .expect(200);
    expect(rev.body).toMatchObject({ status: 'PARTIAL', paid: '900.000' });
    const after = await pnlTotals(app);
    expect(before.expenses.minus(after.expenses).toFixed(3)).toBe('614.180');
    await http()
      .post(`/national-committee/payments/${last.id}/reverse`)
      .set(vp.auth)
      .send({ reason: 'again' })
      .expect(409);
  });

  it('paying a month nobody calculated calculates it first (fixed only here)', async () => {
    const res = await pay('2026-07', {
      amount: '100',
      location: 'BANK_1',
    }).expect(201);
    expect(res.body).toMatchObject({
      calculated: true,
      total: '798.180',
      status: 'PARTIAL',
    });
  });

  it('V17: a Finance Manager payment waits for VP Finance; approving posts it once', async () => {
    const entries = await prisma.journalEntry.count();
    const res = await pay(
      '2026-08',
      { amount: '200', location: 'BANK_1' },
      fm,
    ).expect(201);
    const approval = (res.body as { approval: { id: string; status: string } })
      .approval;
    expect(approval.status).toBe('PENDING');
    expect(await prisma.journalEntry.count()).toBe(entries);
    expect((await month('2026-08')).pendingApprovals).toHaveLength(1);

    await http()
      .post(`/approvals/${approval.id}/approve`)
      .set(vp.auth)
      .expect(200);
    expect(await prisma.journalEntry.count()).toBe(entries + 1);
    const m = await month('2026-08');
    expect(m).toMatchObject({ paid: '200.000', status: 'PARTIAL' });
    expect(m.pendingApprovals).toHaveLength(0);
  });

  it('moving the pay-by date ("we pay it next month") is audited', async () => {
    const res = await http()
      .patch('/national-committee/2026-09')
      .set(fm.auth)
      .send({ dueDate: '2026-09-15' })
      .expect(200);
    expect(res.body).toMatchObject({ dueDate: '2026-09-15', calculated: true });
    expect(
      await prisma.auditLog.count({
        where: { action: 'nc_payable.due_date_changed' },
      }),
    ).toBe(1);
  });

  it('the year table: newest month first, uncalculated months shown but never "late"', async () => {
    const res = await http()
      .get('/national-committee?year=2026')
      .set(viewer.auth)
      .expect(200);
    const rows = (
      res.body as {
        months: { month: string; status: string; overdue: boolean }[];
      }
    ).months;
    expect(rows.map((r) => r.month)).toEqual([
      '2026-11',
      '2026-10',
      '2026-09',
      '2026-08',
      '2026-07',
      '2026-06',
      '2026-05',
      '2026-04',
      '2026-03',
      '2026-02',
      '2026-01',
    ]);
    const oct = rows.find((r) => r.month === '2026-10')!;
    expect(oct).toMatchObject({ status: 'NOT_CALCULATED', overdue: false });
    // July was calculated, is partly paid and its pay-by date (31 August) has passed.
    expect(rows.find((r) => r.month === '2026-07')).toMatchObject({
      status: 'PARTIAL',
      overdue: true,
    });
  });

  it('refuses viewers, future months and bad month formats', async () => {
    await pay('2026-06', { amount: '1', location: 'BANK_1' }, viewer).expect(
      403,
    );
    await http()
      .post('/national-committee/2026-12/calculate')
      .set(vp.auth)
      .expect(400);
    await http().get('/national-committee/2026-13').set(vp.auth).expect(400);
    await pay('2026-06', { amount: '1', location: 'PERSONAL_FUNDS' }).expect(
      400,
    );
  });
});
