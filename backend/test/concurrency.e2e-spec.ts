import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role, TransactionStatus } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

const OFFICE = 'LC | Overhead Costs: (Office)';
const ROUNDS = 8;

/**
 * Review issue H1: a reimbursement and a reversal of the same personal-funds expense
 * sent at the same moment must never both succeed.
 */
describe('Concurrency (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let ledger: LedgerService;
  let data: TestData;
  let acc: Record<string, string>;
  let fm: TestUser;
  let vp: TestUser;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    await app.listen(0); // one shared server, so the requests really run concurrently
    prisma = app.get(PrismaService);
    ledger = app.get(LedgerService);
    data = new TestData(app);
    acc = await data.accounts();
    fm = await data.user(Role.FINANCE_MANAGER);
    vp = await data.user(Role.VP_FINANCE);
    await data.fund(fm, 'BANK_1');
  });

  afterAll(async () => {
    await app.close();
  });

  async function personalExpense(memberId: string, amount: string) {
    const supplier = await data.other();
    const res = await http()
      .post('/transactions')
      .set(fm.auth)
      .send({
        type: 'EXPENSE',
        amount,
        accountId: acc[OFFICE],
        paymentSource: 'PERSONAL_FUNDS',
        paidByMemberId: memberId,
        payeeId: supplier.id,
        status: 'DONE',
      })
      .expect(201);
    return (res.body as { id: string }).id;
  }

  it('reimbursement vs reversal of the same expense: exactly one wins', async () => {
    for (let round = 0; round < ROUNDS; round++) {
      const member = await data.member();
      // A second, unrelated debt: the overdraw guard alone can't stop the race.
      await personalExpense(member.id, '500');
      const target = await personalExpense(member.id, '100');

      const [reimb, reverse] = await Promise.all([
        http()
          .post('/treasury/reimbursements')
          .set(fm.auth)
          .send({
            memberId: member.id,
            fromLocation: 'BANK_1',
            expenses: [{ transactionId: target }],
          }),
        http()
          .post(`/transactions/${target}/reverse`)
          .set(vp.auth)
          .send({ reason: 'concurrency test' }),
      ]);

      const ok = [reimb.status === 201, reverse.status === 200];
      expect(ok.filter(Boolean)).toHaveLength(1);
      const loser = ok[0] ? reverse : reimb;
      expect([400, 409]).toContain(loser.status);

      const event = await prisma.financialEvent.findUniqueOrThrow({
        where: { id: target },
      });
      const activeAllocations = await prisma.reimbursementAllocation.count({
        where: { financialEventId: target, movement: { reversedAt: null } },
      });
      // Never a cancelled expense that was also paid back.
      if (event.status === TransactionStatus.VOIDED)
        expect(activeAllocations).toBe(0);
      else expect(activeAllocations).toBe(1);

      // Either way the LC still owes exactly the other 500.
      const owed = await ledger.accountBalance('OWED_TO_MEMBERS', {
        personId: member.id,
      });
      expect(owed.toFixed(3)).toBe('500.000');
    }
  });

  it('every journal entry is balanced', async () => {
    const unbalanced = await prisma.$queryRaw<{ id: string }[]>(
      Prisma.sql`SELECT "entryId" AS id FROM journal_lines GROUP BY "entryId" HAVING sum(debit) <> sum(credit)`,
    );
    expect(unbalanced).toEqual([]);
  });
});
