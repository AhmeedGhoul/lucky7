import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import {
  cleanVariableData,
  KEPT_TABLES,
  VARIABLE_TABLES,
} from '../src/maintenance/clean-variable-data';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData } from './helpers';

const OFFICE = 'LC | Overhead Costs: (Office)';

/**
 * V34: the one-off clean-up empties everything that varies and keeps the set-up. Runs last: it
 * empties the test database (global-setup resets it before every run).
 */
describe('Clean the variable data (V34, e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    data = new TestData(app);
  });

  afterAll(async () => {
    await app.close();
  });

  const count = async (t: string) =>
    Number(
      (
        await prisma.$queryRawUnsafe<{ n: bigint }[]>(
          `SELECT count(*)::bigint AS n FROM "${t}"`,
        )
      )[0].n,
    );

  it('a dry run changes nothing', async () => {
    const vp = await data.user(Role.VP_FINANCE);
    await data.fund(vp, 'BANK_1', '500');
    const before = await count('journal_entries');
    expect(before).toBeGreaterThan(0);
    await cleanVariableData(prisma, { apply: false, log: () => {} });
    expect(await count('journal_entries')).toBe(before);
  });

  it('removes every variable record, keeps users and the set-up, and the protection is back on', async () => {
    const vp = await data.user(Role.VP_FINANCE);
    const acc = await data.accounts();
    const supplier = await data.other('Clean supplier');
    await data.fund(vp, 'BANK_2', '500');
    await request(app.getHttpServer())
      .post('/transactions')
      .set(vp.auth)
      .send({
        type: 'EXPENSE',
        amount: '10',
        accountId: acc[OFFICE],
        paymentSource: 'BANK_2',
        payeeId: supplier.id,
        status: 'DONE',
      })
      .expect(201);
    await request(app.getHttpServer())
      .post('/todos')
      .set(vp.auth)
      .send({ title: 'Clean me' })
      .expect(201);
    const member = await data.member();
    await prisma.user.update({
      where: { id: vp.id },
      data: { personId: member.id },
    });
    const kept: Record<string, number> = {};
    for (const t of KEPT_TABLES) kept[t] = await count(t);

    await cleanVariableData(prisma, { apply: true, log: () => {} });

    for (const t of VARIABLE_TABLES)
      expect([t, await count(t)]).toEqual([t, 0]);
    for (const t of KEPT_TABLES)
      expect([t, await count(t)]).toEqual([t, kept[t]]);
    expect(
      (await prisma.user.findUniqueOrThrow({ where: { id: vp.id } })).personId,
    ).toBeNull();
    // The ledger and audit log are protected again.
    await expect(
      prisma.$executeRawUnsafe(`TRUNCATE "journal_entries"`),
    ).rejects.toThrow();
    // The app still works on the clean database: the VP can sign in and see an empty book.
    const fresh = await data.user(Role.FINANCE_MANAGER);
    const list = await request(app.getHttpServer())
      .get('/transactions')
      .set(fresh.auth)
      .expect(200);
    expect((list.body as { items: unknown[] }).items).toHaveLength(0);
  });
});
