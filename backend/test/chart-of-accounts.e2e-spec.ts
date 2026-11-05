import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { TestData, TestUser } from './helpers';

interface Node {
  name: string;
  classification: string;
  isPostable: boolean;
  isRefund: boolean;
  children: Node[];
}
const leaves = (nodes: Node[]) =>
  nodes.flatMap((n) => (n.isPostable ? [n] : n.children));

/** GET /chart-of-accounts: the account picker of the transaction form (spec §4.1). */
describe('Chart of Accounts (e2e)', () => {
  let app: INestApplication<App>;
  let fm: TestUser;
  const get = (q = '') =>
    request(app.getHttpServer()).get(`/chart-of-accounts${q}`).set(fm.auth);

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    fm = await new TestData(app).user(Role.FINANCE_MANAGER);
  });
  afterAll(() => app.close());

  it('requires authentication', async () => {
    await request(app.getHttpServer()).get('/chart-of-accounts').expect(401);
  });

  it('rejects an unknown direction', async () => {
    await get('?direction=transfer').expect(400);
  });

  it('income: revenue and contra-revenue only, refunds flagged', async () => {
    const { items } = (await get('?direction=income').expect(200)).body as {
      items: Node[];
    };
    const all = leaves(items);
    expect(
      all.every((a) =>
        ['REVENUE', 'CONTRA_REVENUE'].includes(a.classification),
      ),
    ).toBe(true);
    expect(all.some((a) => a.isRefund)).toBe(true);
  });

  it('expense: cost classes only', async () => {
    const { items } = (await get('?direction=expense').expect(200)).body as {
      items: Node[];
    };
    const all = leaves(items);
    expect(all.length).toBeGreaterThan(0);
    expect(
      all.every((a) =>
        [
          'DIRECT_COST',
          'EXPENSE',
          'OVERHEAD',
          'AFFILIATION_FEE',
          'LOSS',
        ].includes(a.classification),
      ),
    ).toBe(true);
  });

  it('never returns internal control or cash accounts', async () => {
    const { items } = (await get().expect(200)).body as { items: Node[] };
    const all = leaves(items);
    expect(
      all.some((a) => ['CONTROL', 'ASSET_CASH'].includes(a.classification)),
    ).toBe(false);
  });
});
