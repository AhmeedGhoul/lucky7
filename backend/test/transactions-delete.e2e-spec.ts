import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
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
 * V33: deleting transactions. Draft / Pending: both finance roles. Done or reversed: VP Finance
 * only, with a reason; a Done one is reversed first, so balances and the P&L are as if it never
 * existed, the journal keeps both balanced entries, and the audit log keeps the deleted record.
 */
describe('Delete transactions (V33, e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  let viewer: TestUser;

  const http = () => request(app.getHttpServer());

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
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    viewer = await data.user(Role.VIEWER);
    await data.fund(vp, 'BANK_2');
  });

  afterAll(async () => {
    await app.close();
  });

  async function expense(user: TestUser, status: string, amount = '40') {
    const supplier = await data.other('Delete supplier');
    return (
      await http()
        .post('/transactions')
        .set(user.auth)
        .send({
          type: 'EXPENSE',
          amount,
          accountId: acc[OFFICE],
          paymentSource: 'BANK_2',
          payeeId: supplier.id,
          status,
        })
        .expect(201)
    ).body as Body;
  }

  const bank2 = async () =>
    (await ledger.accountBalance('BANK_2', {})).toFixed(3);

  it('a Draft or Pending one: a Finance Manager deletes it; it is gone and audited', async () => {
    for (const status of ['DRAFT', 'PENDING']) {
      const t = await expense(fm, status);
      await http()
        .delete(`/transactions/${t.id as string}`)
        .set(fm.auth)
        .expect(204);
      await http()
        .get(`/transactions/${t.id as string}`)
        .set(fm.auth)
        .expect(404);
      const audit = await prisma.auditLog.findFirst({
        where: { entityId: t.id as string, action: 'transaction.deleted' },
      });
      expect(audit?.actorUserId).toBe(fm.id);
      expect(audit?.before).toMatchObject({ amount: '40.000' });
    }
  });

  it('a Done one: a Finance Manager may not; VP Finance must give a reason', async () => {
    const t = await expense(vp, 'DONE');
    await http()
      .delete(`/transactions/${t.id as string}`)
      .set(fm.auth)
      .send({ reason: 'Entered twice' })
      .expect(403);
    await http()
      .delete(`/transactions/${t.id as string}`)
      .set(vp.auth)
      .send({})
      .expect(400);
    await http()
      .delete(`/transactions/${t.id as string}`)
      .set(viewer.auth)
      .expect(403);
  });

  it('VP Finance deletes a Done one: balances and the P&L are as before; the journal stays balanced', async () => {
    const bankBefore = await bank2();
    const pnlBefore = await pnlTotals(app);
    const t = await expense(vp, 'DONE', '123.450');
    expect(await bank2()).not.toBe(bankBefore);

    await http()
      .delete(`/transactions/${t.id as string}`)
      .set(vp.auth)
      .send({ reason: 'Entered twice' })
      .expect(204);

    expect(await bank2()).toBe(bankBefore);
    const pnlAfter = await pnlTotals(app);
    expect(pnlAfter.expenses.toFixed(3)).toBe(pnlBefore.expenses.toFixed(3));
    expect(pnlAfter.net.toFixed(3)).toBe(pnlBefore.net.toFixed(3));

    const entries = await prisma.journalEntry.findMany({
      where: { sourceId: t.id as string },
      include: { lines: true },
    });
    expect(entries).toHaveLength(2); // the original and its reversal: nothing posted is erased
    for (const e of entries) {
      const d = e.lines.reduce((s, l) => s.add(l.debit), new Prisma.Decimal(0));
      const c = e.lines.reduce(
        (s, l) => s.add(l.credit),
        new Prisma.Decimal(0),
      );
      expect(d.toFixed(3)).toBe(c.toFixed(3));
    }
    expect(
      await prisma.financialEvent.count({ where: { id: t.id as string } }),
    ).toBe(0);
  });

  it('a waiting approval on it is cancelled', async () => {
    const draft = await expense(fm, 'DRAFT');
    await http()
      .patch(`/transactions/${draft.id as string}`)
      .set(fm.auth)
      .send({ status: 'DONE' })
      .expect(200);
    const waiting = await prisma.approvalRequest.findFirstOrThrow({
      where: { targetId: draft.id as string, status: 'PENDING' },
    });
    await http()
      .delete(`/transactions/${draft.id as string}`)
      .set(fm.auth)
      .expect(204);
    expect(
      (
        await prisma.approvalRequest.findUniqueOrThrow({
          where: { id: waiting.id },
        })
      ).status,
    ).toBe('CANCELLED');
  });

  it('a reimbursed expense cannot be deleted (money depends on it)', async () => {
    const member = await data.member();
    const supplier = await data.other();
    const t = (
      await http()
        .post('/transactions')
        .set(vp.auth)
        .send({
          type: 'EXPENSE',
          amount: '25',
          accountId: acc[OFFICE],
          paymentSource: 'PERSONAL_FUNDS',
          paidByMemberId: member.id,
          payeeId: supplier.id,
          status: 'DONE',
        })
        .expect(201)
    ).body as Body;
    await http()
      .post('/treasury/reimbursements')
      .set(vp.auth)
      .send({
        memberId: member.id,
        fromLocation: 'BANK_2',
        expenses: [{ transactionId: t.id, amount: '25' }],
      })
      .expect(201);
    await http()
      .delete(`/transactions/${t.id as string}`)
      .set(vp.auth)
      .send({ reason: 'Mistake' })
      .expect(409);
  });

  describe('VP Finance has full access (V33)', () => {
    it('a manager waits for "Mark Done"; VP Finance marks it Done directly: the request is settled', async () => {
      const draft = await expense(fm, 'DRAFT', '15');
      await http()
        .patch(`/transactions/${draft.id as string}`)
        .set(fm.auth)
        .send({ status: 'DONE' })
        .expect(200);
      await http()
        .patch(`/transactions/${draft.id as string}`)
        .set(vp.auth)
        .send({ status: 'DONE', date: '2026-11-01' })
        .expect(200);
      const t = (
        await http()
          .get(`/transactions/${draft.id as string}`)
          .set(vp.auth)
          .expect(200)
      ).body as Body;
      expect(t).toMatchObject({ status: 'DONE', date: '2026-11-01' });
      const req = await prisma.approvalRequest.findFirstOrThrow({
        where: { targetId: draft.id as string },
      });
      expect(req.status).toBe('APPROVED');
      expect(req.decidedById).toBe(vp.id);
    });

    it('approving when the bank has no money: refused with the reason, the request stays waiting', async () => {
      const poor = await data.other('Poor supplier');
      const draft = (
        await http()
          .post('/transactions')
          .set(fm.auth)
          .send({
            type: 'EXPENSE',
            amount: '999999999',
            accountId: acc[OFFICE],
            paymentSource: 'BANK_1',
            payeeId: poor.id,
            status: 'DONE',
          })
          .expect(201)
      ).body as Body;
      const req = await prisma.approvalRequest.findFirstOrThrow({
        where: { targetId: draft.id as string, status: 'PENDING' },
      });
      const res = await http()
        .post(`/approvals/${req.id}/approve`)
        .set(vp.auth)
        .expect(400);
      expect(JSON.stringify(res.body)).toMatch(/Bank|money|balance/i);
      expect(
        (
          await prisma.approvalRequest.findUniqueOrThrow({
            where: { id: req.id },
          })
        ).status,
      ).toBe('PENDING');
    });

    it('VP Finance corrects a Done one: the books show only the corrected figure; both are linked', async () => {
      const before = await bank2();
      const t = await expense(vp, 'DONE', '40');
      const corrected = (
        await http()
          .post(`/transactions/${t.id as string}/correct`)
          .set(vp.auth)
          .send({
            type: 'EXPENSE',
            amount: '55',
            accountId: acc[OFFICE],
            paymentSource: 'BANK_2',
            payeeId: (t.payee as { id: string }).id,
            date: '2026-11-02',
            reason: 'The receipt says 55',
          })
          .expect(201)
      ).body as Body;
      expect(corrected).toMatchObject({
        status: 'DONE',
        amount: '55.000',
        date: '2026-11-02',
      });
      expect(new Prisma.Decimal(before).sub(await bank2()).toFixed(3)).toBe(
        '55.000',
      );
      const old = (
        await http()
          .get(`/transactions/${t.id as string}`)
          .set(vp.auth)
          .expect(200)
      ).body as Body;
      expect(old.status).toBe('VOIDED');
      expect(
        (
          await prisma.financialEvent.findUniqueOrThrow({
            where: { id: corrected.id as string },
          })
        ).correctsEventId,
      ).toBe(t.id);
      // A Finance Manager may not; a Draft is edited, not corrected.
      await http()
        .post(`/transactions/${corrected.id as string}/correct`)
        .set(fm.auth)
        .send({
          type: 'EXPENSE',
          amount: '1',
          accountId: acc[OFFICE],
          reason: 'x',
        })
        .expect(403);
      const draft = await expense(vp, 'DRAFT');
      await http()
        .post(`/transactions/${draft.id as string}/correct`)
        .set(vp.auth)
        .send({
          type: 'EXPENSE',
          amount: '1',
          accountId: acc[OFFICE],
          paymentSource: 'BANK_2',
          payeeId: (draft.payee as { id: string }).id,
          reason: 'x',
        })
        .expect(409);
    });

    it('a correction that fails its checks changes nothing', async () => {
      const t = await expense(vp, 'DONE', '12');
      const before = await bank2();
      await http()
        .post(`/transactions/${t.id as string}/correct`)
        .set(vp.auth)
        .send({
          type: 'EXPENSE',
          amount: '12',
          accountId: acc[OFFICE],
          paymentSource: 'BANK_2',
          reason: 'Missing payee',
        })
        .expect(400);
      expect(await bank2()).toBe(before);
      expect(
        (
          (
            await http()
              .get(`/transactions/${t.id as string}`)
              .set(vp.auth)
              .expect(200)
          ).body as Body
        ).status,
      ).toBe('DONE');
    });
  });
});
