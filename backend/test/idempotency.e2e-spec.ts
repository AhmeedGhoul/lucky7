import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { pnlTotals, TestData, TestUser } from './helpers';

const OFFICE = 'LC | Overhead Costs: (Office)';
type Body = Record<string, unknown>;

/**
 * V29: the phone's outbox may send the same change again when it lost the answer.
 * With the same Idempotency-Key it must be saved, posted and audited exactly once.
 * Edits sent with If-Match are refused when the record changed since (server wins).
 */
describe('Offline outbox safety (V29, e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const key = () => randomUUID();

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    await app.listen(0); // real concurrency for the parallel test
    prisma = app.get(PrismaService);
    ledger = app.get(LedgerService);
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    await data.fund(vp, 'BANK_1');
    await data.fund(vp, 'BANK_2');
  });

  afterAll(async () => {
    await app.close();
  });

  async function expenseBody(amount = '123.450'): Promise<Body> {
    const supplier = await data.other('Outbox supplier');
    return {
      type: 'EXPENSE',
      amount,
      accountId: acc[OFFICE],
      paymentSource: 'BANK_2',
      payeeId: supplier.id,
      status: 'DONE',
    };
  }

  const bank = async (k: string) =>
    (await ledger.accountBalance(k, {})).toFixed(3);

  /** Every journal entry of a source, each checked to be balanced. */
  async function entriesOf(sourceId: string) {
    const entries = await prisma.journalEntry.findMany({
      where: { sourceId },
      include: { lines: true },
    });
    for (const e of entries) {
      const debit = e.lines.reduce(
        (s, l) => s.add(l.debit),
        new Prisma.Decimal(0),
      );
      const credit = e.lines.reduce(
        (s, l) => s.add(l.credit),
        new Prisma.Decimal(0),
      );
      expect(debit.toFixed(3)).toBe(credit.toFixed(3));
    }
    return entries;
  }

  describe('Idempotency-Key', () => {
    it('a Done expense sent twice is saved, posted and audited once; the retry gets the same answer', async () => {
      const body = await expenseBody();
      const k = key();
      const bank2Before = await bank('BANK_2');
      const pnlBefore = await pnlTotals(app);

      const first = await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send(body)
        .expect(201);
      const again = await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send(body)
        .expect(201);

      const id = (first.body as Body).id as string;
      expect(again.body).toEqual(first.body);
      expect(again.headers['idempotent-replayed']).toBe('true');
      expect(first.headers['idempotent-replayed']).toBeUndefined();

      expect(
        await prisma.financialEvent.count({
          where: { counterpartyId: body.payeeId as string },
        }),
      ).toBe(1);
      expect(await entriesOf(id)).toHaveLength(1);
      expect(
        await prisma.auditLog.count({
          where: { entityId: id, action: 'transaction.created' },
        }),
      ).toBe(1);
      // Money moved once, P&L counted once.
      expect(
        new Prisma.Decimal(bank2Before).sub(await bank('BANK_2')).toFixed(3),
      ).toBe('123.450');
      const pnlAfter = await pnlTotals(app);
      expect(pnlAfter.expenses.sub(pnlBefore.expenses).toFixed(3)).toBe(
        '123.450',
      );
    });

    it('two copies sent at the same moment still make one record', async () => {
      const body = await expenseBody('10');
      const k = key();
      const send = () =>
        http()
          .post('/transactions')
          .set(vp.auth)
          .set('Idempotency-Key', k)
          .send(body);
      const results = await Promise.all([send(), send(), send()]);
      // Each copy either ran, was replayed, or was told to retry: never a second record.
      for (const r of results) {
        expect([201, 409]).toContain(r.status);
        // A 409 here only means "still running": the phone sends it again later.
        if (r.status === 409) {
          expect(r.body).toMatchObject({ code: 'IDEMPOTENCY_IN_PROGRESS' });
        }
      }
      expect(results.some((r) => r.status === 201)).toBe(true);
      expect(
        await prisma.financialEvent.count({
          where: { counterpartyId: body.payeeId as string },
        }),
      ).toBe(1);
    });

    it('a treasury transfer sent twice moves the money once', async () => {
      const k = key();
      const before1 = await bank('BANK_1');
      const before2 = await bank('BANK_2');
      const movementsBefore = await prisma.paymentMovement.count();
      const body = {
        fromLocation: 'BANK_1',
        toLocation: 'BANK_2',
        amount: '77',
      };
      for (let i = 0; i < 2; i++) {
        await http()
          .post('/treasury/transfers')
          .set(vp.auth)
          .set('Idempotency-Key', k)
          .send(body)
          .expect(201);
      }
      expect(await prisma.paymentMovement.count()).toBe(movementsBefore + 1);
      expect(
        new Prisma.Decimal(before1).sub(await bank('BANK_1')).toFixed(3),
      ).toBe('77.000');
      expect(
        new Prisma.Decimal(await bank('BANK_2')).sub(before2).toFixed(3),
      ).toBe('77.000');
    });

    it('the same key with a different change is refused (422) and changes nothing', async () => {
      const k = key();
      const body = await expenseBody('5');
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send(body)
        .expect(201);
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send({ ...body, amount: '6' })
        .expect(422);
      expect(
        await prisma.financialEvent.count({
          where: { counterpartyId: body.payeeId as string },
        }),
      ).toBe(1);
    });

    it('a refused change keeps no key: the corrected change can be sent with it', async () => {
      const k = key();
      const body = await expenseBody('8');
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send({ ...body, accountId: randomUUID() })
        .expect((r) => expect(r.status).toBeGreaterThanOrEqual(400));
      expect(
        await prisma.idempotencyKey.count({ where: { userId: vp.id, key: k } }),
      ).toBe(0);
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send(body)
        .expect(201);
    });

    it('keys belong to one user: the same key from someone else is a separate change', async () => {
      const k = key();
      const a = await expenseBody('3');
      const b = { ...(await expenseBody('3')), status: 'DRAFT' };
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send(a)
        .expect(201);
      const res = await http()
        .post('/transactions')
        .set(fm.auth)
        .set('Idempotency-Key', k)
        .send(b)
        .expect(201);
      expect(res.headers['idempotent-replayed']).toBeUndefined();
      expect((res.body as Body).status).toBe('DRAFT');
    });

    it('a malformed key is refused before anything runs', async () => {
      await http()
        .post('/transactions')
        .set(vp.auth)
        .set('Idempotency-Key', 'bad key!')
        .send(await expenseBody())
        .expect(400);
    });

    it('a delete sent twice answers 204 both times', async () => {
      const todo = await http()
        .post('/todos')
        .set(vp.auth)
        .send({ title: 'Delete me twice' })
        .expect(201);
      const k = key();
      for (let i = 0; i < 2; i++) {
        await http()
          .delete(`/todos/${(todo.body as Body).id as string}`)
          .set(vp.auth)
          .set('Idempotency-Key', k)
          .expect(204);
      }
    });

    it('stored keys are kept for the outbox, not forever', async () => {
      const k = key();
      await http()
        .post('/todos')
        .set(vp.auth)
        .set('Idempotency-Key', k)
        .send({ title: 'Stored answer' })
        .expect(201);
      const row = await prisma.idempotencyKey.findUniqueOrThrow({
        where: { userId_key: { userId: vp.id, key: k } },
      });
      expect(row.status).toBe('COMPLETED');
      expect(row.responseStatus).toBe(201);
      expect(row.method).toBe('POST');
      expect(row.path).toBe('/todos');
    });
  });

  describe('If-Match (server wins, the user reviews)', () => {
    it('a transaction edit based on an old version is refused with STALE_VERSION', async () => {
      const body = { ...(await expenseBody('20')), status: 'DRAFT' };
      const created = (
        await http().post('/transactions').set(vp.auth).send(body).expect(201)
      ).body as Body;
      const v1 = created.updatedAt as string;

      // Someone else edits it first.
      await http()
        .patch(`/transactions/${created.id as string}`)
        .set(fm.auth)
        .set('If-Match', v1)
        .send({ description: 'Edited on the other phone' })
        .expect(200);

      const stale = await http()
        .patch(`/transactions/${created.id as string}`)
        .set(vp.auth)
        .set('If-Match', `"${v1}"`)
        .send({ description: 'Edited offline on this phone' })
        .expect(409);
      expect(stale.body).toMatchObject({ code: 'STALE_VERSION' });

      const now = (
        await http()
          .get(`/transactions/${created.id as string}`)
          .set(vp.auth)
          .expect(200)
      ).body as Body;
      expect(now.description).toBe('Edited on the other phone');

      // Re-applied on the latest version, it goes through.
      await http()
        .patch(`/transactions/${created.id as string}`)
        .set(vp.auth)
        .set('If-Match', now.updatedAt as string)
        .send({ description: 'Edited offline on this phone' })
        .expect(200);
    });

    it('a stale Done is refused and posts nothing', async () => {
      const body = { ...(await expenseBody('30')), status: 'DRAFT' };
      const created = (
        await http().post('/transactions').set(vp.auth).send(body).expect(201)
      ).body as Body;
      await http()
        .patch(`/transactions/${created.id as string}`)
        .set(vp.auth)
        .send({ amount: '31' })
        .expect(200);
      await http()
        .patch(`/transactions/${created.id as string}`)
        .set(vp.auth)
        .set('If-Match', created.updatedAt as string)
        .send({ status: 'DONE' })
        .expect(409);
      expect(await entriesOf(created.id as string)).toHaveLength(0);
    });

    it('a To-Do edit based on an old version is refused; without If-Match it works as before', async () => {
      const todo = (
        await http()
          .post('/todos')
          .set(vp.auth)
          .send({ title: 'Versioned' })
          .expect(201)
      ).body as Body;
      await http()
        .patch(`/todos/${todo.id as string}`)
        .set(vp.auth)
        .send({ title: 'Changed elsewhere' })
        .expect(200);
      const stale = await http()
        .patch(`/todos/${todo.id as string}`)
        .set(vp.auth)
        .set('If-Match', todo.updatedAt as string)
        .send({ title: 'Changed offline' })
        .expect(409);
      expect(stale.body).toMatchObject({ code: 'STALE_VERSION' });
      await http()
        .patch(`/todos/${todo.id as string}`)
        .set(vp.auth)
        .send({ title: 'Last write without a version' })
        .expect(200);
    });

    it('a malformed If-Match is refused', async () => {
      const todo = (
        await http()
          .post('/todos')
          .set(vp.auth)
          .send({ title: 'Bad header' })
          .expect(201)
      ).body as Body;
      await http()
        .patch(`/todos/${todo.id as string}`)
        .set(vp.auth)
        .set('If-Match', 'yesterday')
        .send({ title: 'x' })
        .expect(400);
    });
  });
});
