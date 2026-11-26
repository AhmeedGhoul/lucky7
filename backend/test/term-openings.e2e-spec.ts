import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { JournalSourceType, MovementType, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

/** 10 February 2027: term 2027.28 has just started (it began on 1 February). */
const NOW = new Date('2027-02-10T10:00:00Z');
type Opening = {
  decided: boolean;
  mode: string | null;
  bookAmount: string;
  startAmount: string | null;
};
type Term = {
  label: string;
  from: string;
  to: string;
  previous: { label: string };
  openings: Record<string, Opening>;
};

/**
 * V42: at a new term, VP Finance starts each location from the balance it carries (KEEP) or from a
 * new value (SET). Only the difference posts, on 1 February, against opening balance equity.
 */
describe('Term openings (V42, e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let vp: TestUser;
  let fm: TestUser;
  const http = () => request(app.getHttpServer());
  const term = async () =>
    (await http().get('/treasury/term').set(vp.auth).expect(200)).body as Term;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    const data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    const lender = await data.other('Term lender');
    // Last term: 500 into Attijari... and UIB, on 15 January 2027.
    for (const location of ['BANK_1', 'BANK_2']) {
      await http()
        .post('/treasury/deposits')
        .set(vp.auth)
        .send({
          location,
          amount: '500',
          nature: 'LOAN',
          lenderId: lender.id,
          date: '2027-01-15',
        })
        .expect(201);
    }
  });

  afterAll(async () => {
    await app.close();
  });

  it('shows the current term and what the books carry into it', async () => {
    const t = await term();
    expect(t).toMatchObject({
      label: '2027.28',
      from: '2027-02-01',
      to: '2028-01-31',
      previous: { label: '2026.27' },
    });
    expect(Number(t.openings.BANK_1.bookAmount)).toBeGreaterThanOrEqual(500);
    expect(t.openings.BANK_1.decided).toBe(false);
    // Money was in the books before 1 February 2027: not the first term.
    expect((t as unknown as { firstTerm: boolean }).firstTerm).toBe(false);
  });

  it('SET posts only the difference on 1 February, against equity, never P&L', async () => {
    const before = (await term()).openings.BANK_1.bookAmount;
    const start = (Number(before) - 50).toFixed(3);
    await http()
      .post('/treasury/term-openings')
      .set(fm.auth)
      .send({ location: 'BANK_1', mode: 'SET', amount: start })
      .expect(403);
    const res = (
      await http()
        .post('/treasury/term-openings')
        .set(vp.auth)
        .send({ location: 'BANK_1', mode: 'SET', amount: start })
        .expect(201)
    ).body as Term;
    expect(res.openings.BANK_1).toMatchObject({
      decided: true,
      mode: 'SET',
      bookAmount: before,
      startAmount: start,
    });

    const mv = await prisma.paymentMovement.findFirstOrThrow({
      where: { type: MovementType.TERM_OPENING },
      include: { fromAccount: true },
    });
    expect(mv.amount.toFixed(3)).toBe('50.000');
    expect(mv.fromAccount?.systemKey).toBe('BANK_1');
    expect(mv.date.toISOString().slice(0, 10)).toBe('2027-02-01');
    const entry = await prisma.journalEntry.findFirstOrThrow({
      where: {
        sourceType: JournalSourceType.PAYMENT_MOVEMENT,
        sourceId: mv.id,
      },
      include: { lines: { include: { account: true } } },
    });
    const debit = entry.lines.reduce((s, l) => s + Number(l.debit), 0);
    const credit = entry.lines.reduce((s, l) => s + Number(l.credit), 0);
    expect(debit).toBe(credit);
    expect(entry.lines.map((l) => l.account.systemKey).sort()).toEqual([
      'BANK_1',
      'OPENING_BALANCE_EQUITY',
    ]);

    // Decided once per term.
    await http()
      .post('/treasury/term-openings')
      .set(vp.auth)
      .send({ location: 'BANK_1', mode: 'KEEP' })
      .expect(409);
  });

  it('KEEP posts nothing', async () => {
    const count = await prisma.paymentMovement.count();
    const res = (
      await http()
        .post('/treasury/term-openings')
        .set(vp.auth)
        .send({ location: 'BANK_2', mode: 'KEEP' })
        .expect(201)
    ).body as Term;
    expect(res.openings.BANK_2).toMatchObject({ decided: true, mode: 'KEEP' });
    expect(res.openings.BANK_2.startAmount).toBe(
      res.openings.BANK_2.bookAmount,
    );
    expect(await prisma.paymentMovement.count()).toBe(count);
  });

  it('reversing the movement lets the VP decide again', async () => {
    const mv = await prisma.paymentMovement.findFirstOrThrow({
      where: { type: MovementType.TERM_OPENING, reversedAt: null },
    });
    await http()
      .post(`/treasury/movements/${mv.id}/reverse`)
      .set(vp.auth)
      .send({ reason: 'Counted again' })
      .expect(200);
    expect((await term()).openings.BANK_1.decided).toBe(false);
  });
});
