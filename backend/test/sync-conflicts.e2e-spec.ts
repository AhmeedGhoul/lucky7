import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { TestData, TestUser } from './helpers';

type Body = Record<string, unknown>;

/**
 * V31: an edit made offline that clashes with a newer version. The phone reports it; VP Finance sees
 * every open conflict, others their own; over someone else's change only VP Finance may apply the
 * offline change; the decision is stored (records never change here).
 */
describe('Offline edit conflicts (V31, e2e)', () => {
  let app: INestApplication<App>;
  let data: TestData;
  let vp: TestUser;
  let sami: TestUser; // Finance Manager who edited offline
  let lina: TestUser; // Finance Manager whose edit reached the server first
  let viewer: TestUser;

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
    sami = await data.user(Role.FINANCE_MANAGER);
    lina = await data.user(Role.FINANCE_MANAGER);
    viewer = await data.user(Role.VIEWER);
  });

  afterAll(async () => {
    await app.close();
  });

  const report = (user: TestUser, body: Body) =>
    http().post('/sync-conflicts').set(user.auth).send(body);

  async function samiClashesWithLina() {
    const todo = (
      await http()
        .post('/todos')
        .set(sami.auth)
        .send({ title: 'Call the bank' })
        .expect(201)
    ).body as Body;
    await http()
      .patch(`/todos/${todo.id as string}`)
      .set(lina.auth)
      .send({ title: 'Call the bank about the fees' })
      .expect(200);
    const stale = await http()
      .patch(`/todos/${todo.id as string}`)
      .set(sami.auth)
      .set('If-Match', todo.updatedAt as string)
      .send({ title: 'Call the bank tomorrow' })
      .expect(409);
    return { todo, stale: stale.body as Body };
  }

  it('the 409 says who saved the newer version, and when', async () => {
    const { stale } = await samiClashesWithLina();
    expect(stale).toMatchObject({
      code: 'STALE_VERSION',
      conflict: { changedBy: { id: lina.id } },
    });
    expect(typeof (stale.conflict as { changedAt: string }).changedAt).toBe(
      'string',
    );
  });

  it('reported once even when sent twice; VP Finance sees it, the other manager does not', async () => {
    const { todo, stale } = await samiClashesWithLina();
    const clientChangeId = `${randomUUID()}:1`;
    const body = {
      clientChangeId,
      entityType: 'todo',
      entityId: todo.id,
      label: 'Edit To-Do: Call the bank tomorrow',
      attempted: { title: 'Call the bank tomorrow' },
      changedById: (stale.conflict as { changedBy: { id: string } }).changedBy
        .id,
      changedAt: (stale.conflict as { changedAt: string }).changedAt,
    };
    const first = (await report(sami, body).expect(201)).body as Body;
    const again = (await report(sami, body).expect(201)).body as Body;
    expect(again.id).toBe(first.id);
    expect(first).toMatchObject({
      status: 'OPEN',
      owner: { id: sami.id },
      changedBy: { id: lina.id },
      canKeepServer: true,
      canApplyMine: false, // over Lina's change: VP Finance decides
    });

    const ids = async (u: TestUser) =>
      (
        (await http().get('/sync-conflicts').set(u.auth).expect(200)).body as {
          items: Body[];
        }
      ).items.map((i) => i.id);
    expect(await ids(vp)).toContain(first.id);
    expect(await ids(sami)).toContain(first.id);
    expect(await ids(lina)).not.toContain(first.id);
    expect(await ids(viewer)).not.toContain(first.id);
    await http()
      .get(`/sync-conflicts/${first.id as string}`)
      .set(lina.auth)
      .expect(404);

    const vpView = (
      await http()
        .get(`/sync-conflicts/${first.id as string}`)
        .set(vp.auth)
        .expect(200)
    ).body as Body;
    expect(vpView).toMatchObject({ canKeepServer: true, canApplyMine: true });
  });

  it('over another manager’s change: the owner may only keep it; VP Finance may apply the offline change', async () => {
    const { todo, stale } = await samiClashesWithLina();
    const c = (
      await report(sami, {
        clientChangeId: `${randomUUID()}:1`,
        entityType: 'todo',
        entityId: todo.id,
        label: 'Edit To-Do',
        changedById: (stale.conflict as { changedBy: { id: string } }).changedBy
          .id,
      }).expect(201)
    ).body as Body;
    await http()
      .post(`/sync-conflicts/${c.id as string}/resolve`)
      .set(sami.auth)
      .send({ resolution: 'APPLY_MINE' })
      .expect(403);
    await http()
      .post(`/sync-conflicts/${c.id as string}/resolve`)
      .set(lina.auth)
      .send({ resolution: 'KEEP_SERVER' })
      .expect(404);
    const decided = (
      await http()
        .post(`/sync-conflicts/${c.id as string}/resolve`)
        .set(vp.auth)
        .send({ resolution: 'APPLY_MINE' })
        .expect(200)
    ).body as Body;
    expect(decided).toMatchObject({
      status: 'RESOLVED',
      resolution: 'APPLY_MINE',
      resolvedBy: { id: vp.id },
      canApplyMine: false,
    });
    // Decided once only.
    await http()
      .post(`/sync-conflicts/${c.id as string}/resolve`)
      .set(vp.auth)
      .send({ resolution: 'KEEP_SERVER' })
      .expect(409);
    // The owner's phone reads the decision.
    expect(
      (
        await http()
          .get(`/sync-conflicts/${c.id as string}`)
          .set(sami.auth)
          .expect(200)
      ).body,
    ).toMatchObject({ resolution: 'APPLY_MINE' });
  });

  it('over their own earlier change (another phone), the owner decides', async () => {
    const c = (
      await report(sami, {
        clientChangeId: `${randomUUID()}:1`,
        entityType: 'transaction',
        label: 'Edit expense',
        changedById: sami.id,
      }).expect(201)
    ).body as Body;
    expect(c).toMatchObject({ canApplyMine: true });
    await http()
      .post(`/sync-conflicts/${c.id as string}/resolve`)
      .set(sami.auth)
      .send({ resolution: 'APPLY_MINE' })
      .expect(200);
  });

  it('a viewer reports nothing; bad input is refused', async () => {
    await report(viewer, {
      clientChangeId: 'x:1',
      entityType: 'todo',
      label: 'x',
    }).expect(403);
    await report(sami, {
      clientChangeId: 'x:1',
      entityType: 'movement',
      label: 'x',
    }).expect(400);
  });

  it('VP Finance is told there are conflicts waiting', async () => {
    const res = await http().get('/notifications').set(vp.auth).expect(200);
    const kinds = (res.body as { items: { kind: string }[] }).items.map(
      (i) => i.kind,
    );
    expect(kinds).toContain('SYNC_CONFLICTS');
  });
});
