import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

type Body = Record<string, unknown>;
interface Approval {
  id: string;
  kind: string;
  status: string;
  summary: string;
  amount: string | null;
  requestedBy: { id: string };
  resultId: string | null;
  note: string | null;
}

/** V17: a Finance Manager's money actions wait for VP Finance. */
describe('Approvals (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;
  let acc: Record<string, string>;
  const http = () => request(app.getHttpServer());
  const approve = (id: string, user: TestUser = vp) =>
    http().post(`/approvals/${id}/approve`).set(user.auth);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    ledger = app.get(LedgerService);
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    viewer = await data.user(Role.VIEWER);
    acc = await data.accounts();
    await data.fund(vp, 'BANK_1', '500');
  });

  afterAll(async () => {
    await app.close();
  });

  it('Finance Manager "Done" stays a Draft until VP Finance approves; then it posts once', async () => {
    const payee = await data.other('Approval supplier');
    const res = await http()
      .post('/transactions')
      .set(fm.auth)
      .send({
        type: 'EXPENSE',
        amount: '40',
        accountId: acc['LC | Overhead Costs: (Office)'],
        paymentMethod: 'BANK_1',
        payeeId: payee.id,
        status: 'DONE',
      })
      .expect(201);
    const tx = res.body as Body & { id: string; approval: Approval };
    expect(tx.status).toBe('DRAFT');
    expect(tx.approval).toMatchObject({
      kind: 'TRANSACTION_DONE',
      status: 'PENDING',
      amount: '40.000',
      requestedBy: { id: fm.id },
    });
    const entries = () =>
      prisma.journalEntry.count({ where: { sourceId: tx.id } });
    expect(await entries()).toBe(0);

    // Asking twice for the same record is refused.
    await http()
      .patch(`/transactions/${tx.id}`)
      .set(fm.auth)
      .send({ status: 'DONE' })
      .expect(409);
    // The detail says what is waiting.
    const detail = (
      await http().get(`/transactions/${tx.id}`).set(fm.auth).expect(200)
    ).body as { pendingApprovals: Approval[] };
    expect(detail.pendingApprovals.map((a) => a.id)).toEqual([tx.approval.id]);

    // Only VP Finance decides.
    await approve(tx.approval.id, fm).expect(403);
    await approve(tx.approval.id, viewer).expect(403);
    const done = (await approve(tx.approval.id).expect(200)).body as Approval;
    expect(done).toMatchObject({ status: 'APPROVED', resultId: tx.id });
    const after = (
      await http().get(`/transactions/${tx.id}`).set(vp.auth).expect(200)
    ).body as { status: string };
    expect(after.status).toBe('DONE');
    expect(await entries()).toBe(1);
    await approve(tx.approval.id).expect(409); // never twice
  });

  it('a treasury operation waits; approval applies it as the requester; a failing one stays waiting; reject needs a note', async () => {
    const before = await ledger.accountBalance('BANK_2');
    const res = (
      await http()
        .post('/treasury/transfers')
        .set(fm.auth)
        .send({ fromLocation: 'BANK_1', toLocation: 'BANK_2', amount: '25' })
        .expect(201)
    ).body as { approval: Approval };
    expect(res.approval).toMatchObject({
      kind: 'TREASURY_OPERATION',
      summary: 'Transfer 25.000 TND Bank Account 1 → Bank Account 2',
    });
    expect((await ledger.accountBalance('BANK_2')).equals(before)).toBe(true);

    const ok = (await approve(res.approval.id).expect(200)).body as Approval;
    expect(ok.resultId).toBeTruthy();
    const movement = await prisma.paymentMovement.findUniqueOrThrow({
      where: { id: ok.resultId! },
    });
    expect(movement.createdById).toBe(fm.id);
    expect(
      (await ledger.accountBalance('BANK_2')).minus(before).toFixed(3),
    ).toBe('25.000');

    // More than Bank 1 holds: approving fails, the request stays PENDING.
    const big = (
      await http()
        .post('/treasury/transfers')
        .set(fm.auth)
        .send({
          fromLocation: 'BANK_1',
          toLocation: 'BANK_2',
          amount: '999999999',
        })
        .expect(201)
    ).body as { approval: Approval };
    await approve(big.approval.id).expect(400);
    const list = (
      await http().get('/approvals?status=PENDING').set(vp.auth).expect(200)
    ).body as { items: Approval[] };
    expect(list.items.map((a) => a.id)).toContain(big.approval.id);

    await http()
      .post(`/approvals/${big.approval.id}/reject`)
      .set(vp.auth)
      .send({ note: ' ' })
      .expect(400);
    const rejected = (
      await http()
        .post(`/approvals/${big.approval.id}/reject`)
        .set(vp.auth)
        .send({ note: 'Bank 1 does not have this' })
        .expect(200)
    ).body as Approval;
    expect(rejected).toMatchObject({
      status: 'REJECTED',
      note: 'Bank 1 does not have this',
    });
  });

  it('the requester can cancel; others cannot; a Finance Manager only sees their own', async () => {
    const other = await data.user(Role.FINANCE_MANAGER);
    const res = (
      await http()
        .post('/treasury/transfers')
        .set(fm.auth)
        .send({ fromLocation: 'BANK_1', toLocation: 'BANK_2', amount: '1' })
        .expect(201)
    ).body as { approval: Approval };
    await http()
      .post(`/approvals/${res.approval.id}/cancel`)
      .set(other.auth)
      .expect(403);
    const mine = (await http().get('/approvals').set(other.auth).expect(200))
      .body as { items: Approval[] };
    expect(mine.items).toEqual([]);
    const cancelled = (
      await http()
        .post(`/approvals/${res.approval.id}/cancel`)
        .set(fm.auth)
        .expect(200)
    ).body as Approval;
    expect(cancelled.status).toBe('CANCELLED');
    const count = (
      await http().get('/approvals/pending-count').set(vp.auth).expect(200)
    ).body as { pending: number };
    expect(typeof count.pending).toBe('number');
  });

  it('VP Finance acts directly, without a request', async () => {
    const res = (
      await http()
        .post('/treasury/transfers')
        .set(vp.auth)
        .send({ fromLocation: 'BANK_1', toLocation: 'BANK_2', amount: '1' })
        .expect(201)
    ).body as Body;
    expect(res.approval).toBeUndefined();
    expect(res).toMatchObject({ activity: 'BANK_TRANSFER' });
  });
});
