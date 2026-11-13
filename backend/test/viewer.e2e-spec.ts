import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { TestData, TestUser } from './helpers';

/** V15: the VIEWER role sees everything and changes nothing. */
describe('Viewer role (e2e)', () => {
  let app: INestApplication<App>;
  let data: TestData;
  let vp: TestUser;
  let viewer: TestUser;
  let acc: Record<string, string>;
  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    viewer = await data.user(Role.VIEWER);
    acc = await data.accounts();
  });

  afterAll(async () => {
    await app.close();
  });

  it('reads every area', async () => {
    for (const path of [
      '/transactions',
      '/treasury/balances',
      '/treasury/movements',
      '/people',
      '/exchange/participants',
      '/reports/pnl',
      '/dashboard',
      '/chart-of-accounts',
      '/auth/me',
    ])
      await http().get(path).set(viewer.auth).expect(200);
  });

  it('cannot change anything: transactions, treasury, people, exchange, users', async () => {
    const office = acc['LC | Overhead Costs: (Office)'];
    const writes: [string, string, object][] = [
      [
        'post',
        '/transactions',
        { type: 'EXPENSE', amount: '1', accountId: office },
      ],
      [
        'post',
        '/treasury/transfers',
        { fromLocation: 'BANK_1', toLocation: 'BANK_2', amount: '1' },
      ],
      ['post', '/people', { type: 'OTHER', fullName: 'Nope' }],
      [
        'post',
        '/users',
        {
          email: 'x@test.org',
          fullName: 'X',
          role: 'VIEWER',
          password: 'long-enough-password',
        },
      ],
      ['post', '/exchange/sync', {}],
    ];
    for (const [method, path, body] of writes) {
      const res = await (
        method === 'post' ? http().post(path) : http().patch(path)
      )
        .set(viewer.auth)
        .send(body)
        .expect(403);
      expect(JSON.stringify(res.body)).toMatch(
        /cannot change|permission|Only VP/i,
      );
    }
  });

  it('VP Finance creates a viewer; a viewer can sign out', async () => {
    const created = await http()
      .post('/users')
      .set(vp.auth)
      .send({
        email: `viewer-${Date.now()}@test.org`,
        fullName: 'Test Viewer',
        role: 'VIEWER',
        password: 'a-long-test-password',
      })
      .expect(201);
    expect(created.body).toMatchObject({ role: 'VIEWER', isActive: true });
    await http()
      .post('/auth/logout')
      .set(viewer.auth)
      .send({ refreshToken: viewer.refreshToken })
      .expect(204);
  });
});
