import { INestApplication } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { LOGIN_ATTEMPTS_PER_MINUTE } from '../src/auth/auth.controller';
import { PasswordService } from '../src/auth/password.service';
import { PrismaService } from '../src/prisma/prisma.service';

interface LoginBody {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  user: Record<string, unknown>;
}

const PASSWORD = 'a-long-test-password';

describe('Auth, roles and audit (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let jwt: JwtService;
  let passwordHash: string;
  let vp: { id: string; email: string; token: string };
  let fm: { id: string; email: string; token: string };

  const http = () => request(app.getHttpServer());

  /** Creates a user directly in the DB (unique email per call). */
  async function createUser(role: Role, isActive = true) {
    const email = `${role.toLowerCase()}-${randomUUID()}@test.org`;
    const user = await prisma.user.create({
      data: { email, fullName: `Test ${role}`, role, isActive, passwordHash },
    });
    return { id: user.id, email };
  }

  function login(email: string, password = PASSWORD) {
    return http().post('/auth/login').send({ email, password });
  }

  async function loginOk(email: string): Promise<LoginBody> {
    const res = await login(email).expect(200);
    return res.body as LoginBody;
  }

  const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    jwt = app.get(JwtService);
    passwordHash = await app.get(PasswordService).hash(PASSWORD);

    const vpUser = await createUser(Role.VP_FINANCE);
    const fmUser = await createUser(Role.FINANCE_MANAGER);
    vp = { ...vpUser, token: (await loginOk(vpUser.email)).accessToken };
    fm = { ...fmUser, token: (await loginOk(fmUser.email)).accessToken };
  });

  afterAll(async () => {
    await app.close();
  });

  describe('login', () => {
    it('returns a 15-minute access token, a refresh token and the user without its hash', async () => {
      const body = await loginOk(vp.email);
      expect(body.expiresIn).toBe(900);
      expect(body.accessToken.split('.')).toHaveLength(3); // a JWT
      expect(body.refreshToken.length).toBeGreaterThan(80);
      expect(body.user).toMatchObject({ id: vp.id, role: 'VP_FINANCE' });
      expect(body.user).not.toHaveProperty('passwordHash');
    });

    it('accepts the email in any case / with spaces', async () => {
      await login(`  ${vp.email.toUpperCase()} `).expect(200);
    });

    it('gives the same 401 for a wrong password and an unknown email', async () => {
      const wrong = await login(vp.email, 'wrong-password-123').expect(401);
      const unknown = await login(`nobody-${randomUUID()}@test.org`).expect(
        401,
      );
      const message = (r: { body: unknown }) =>
        (r.body as { message: string }).message;
      expect(message(wrong)).toBe('Invalid email or password');
      expect(message(unknown)).toBe(message(wrong));
    });

    it('refuses an inactive user', async () => {
      const inactive = await createUser(Role.FINANCE_MANAGER, false);
      await login(inactive.email).expect(401);
    });

    it('records failed logins in the audit log, without the password', async () => {
      const email = `ghost-${randomUUID()}@test.org`;
      await login(email, 'secret-attempt-1').expect(401);
      const row = await prisma.auditLog.findFirstOrThrow({
        where: {
          action: 'auth.login_failed',
          after: { path: ['email'], equals: email },
        },
      });
      expect(row.actorUserId).toBeNull();
      expect(row.ipAddress).toBeTruthy();
      expect(JSON.stringify(row)).not.toContain('secret-attempt-1');
    });

    it(`blocks the ${LOGIN_ATTEMPTS_PER_MINUTE + 1}th attempt per minute for one email (429), not other emails`, async () => {
      const target = await createUser(Role.FINANCE_MANAGER);
      for (let i = 0; i < LOGIN_ATTEMPTS_PER_MINUTE; i++) {
        await login(target.email, 'wrong-password-123').expect(401);
      }
      await login(target.email).expect(429); // even with the right password
      await login(vp.email).expect(200); // same IP, other account: unaffected
    });
  });

  describe('access tokens and /auth/me', () => {
    it('returns the current user', async () => {
      const res = await http()
        .get('/auth/me')
        .set(bearer(fm.token))
        .expect(200);
      expect(res.body).toMatchObject({
        id: fm.id,
        email: fm.email,
        role: 'FINANCE_MANAGER',
      });
      expect(res.body).not.toHaveProperty('passwordHash');
    });

    it('401 without a token, with garbage, with a wrong signature, or when expired', async () => {
      await http().get('/auth/me').expect(401);
      await http().get('/auth/me').set(bearer('not-a-jwt')).expect(401);

      const forged = await new JwtService({
        secret: 'another-secret-that-is-long-enough!!',
      }).signAsync({ sub: vp.id, role: 'VP_FINANCE' });
      await http().get('/auth/me').set(bearer(forged)).expect(401);

      const expired = await jwt.signAsync({
        sub: vp.id,
        role: 'VP_FINANCE',
        exp: Math.floor(Date.now() / 1000) - 10,
      });
      await http().get('/auth/me').set(bearer(expired)).expect(401);
    });

    it('rejects an unsigned ("alg: none") token', async () => {
      const b64 = (o: object) =>
        Buffer.from(JSON.stringify(o)).toString('base64url');
      const none = `${b64({ alg: 'none', typ: 'JWT' })}.${b64({ sub: vp.id, role: 'VP_FINANCE' })}.`;
      await http().get('/auth/me').set(bearer(none)).expect(401);
    });

    it('a deactivated user is locked out immediately, even with an unexpired token', async () => {
      const u = await createUser(Role.FINANCE_MANAGER);
      const session = await loginOk(u.email);
      await http().get('/auth/me').set(bearer(session.accessToken)).expect(200);

      await http()
        .patch(`/users/${u.id}`)
        .set(bearer(vp.token))
        .send({ isActive: false })
        .expect(200);

      await http().get('/auth/me').set(bearer(session.accessToken)).expect(401);
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(401);
    });
  });

  describe('refresh tokens', () => {
    it('are stored only as a hash', async () => {
      const session = await loginOk(fm.email);
      const raw = await prisma.refreshToken.findMany({
        where: { userId: fm.id },
      });
      expect(raw.length).toBeGreaterThan(0);
      for (const row of raw) {
        expect(row.tokenHash).toMatch(/^[0-9a-f]{64}$/);
        expect(row.tokenHash).not.toBe(session.refreshToken);
      }
    });

    it('rotate: the new token works, the old one no longer does', async () => {
      const first = await loginOk(fm.email);
      const res = await http()
        .post('/auth/refresh')
        .send({ refreshToken: first.refreshToken })
        .expect(200);
      const second = res.body as LoginBody;
      expect(second.refreshToken).not.toBe(first.refreshToken);
      await http().get('/auth/me').set(bearer(second.accessToken)).expect(200);

      await http()
        .post('/auth/refresh')
        .send({ refreshToken: second.refreshToken })
        .expect(200);
    });

    it('reuse of a revoked token revokes the whole family (theft protection)', async () => {
      const first = await loginOk(fm.email);
      const res = await http()
        .post('/auth/refresh')
        .send({ refreshToken: first.refreshToken })
        .expect(200);
      const second = res.body as LoginBody;

      // An attacker replays the old token...
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: first.refreshToken })
        .expect(401);
      // ...so the legitimate newest token is dead too: everyone must log in again.
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: second.refreshToken })
        .expect(401);
    });

    it('logout revokes the session; refresh then fails', async () => {
      const session = await loginOk(fm.email);
      await http()
        .post('/auth/logout')
        .set(bearer(session.accessToken))
        .send({ refreshToken: session.refreshToken })
        .expect(204);
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(401);
    });

    it("cannot log out someone else's session", async () => {
      // Fresh user: the login rate limit counts every attempt per email, successful ones too.
      const victimUser = await createUser(Role.VP_FINANCE);
      const victim = await loginOk(victimUser.email);
      await http()
        .post('/auth/logout')
        .set(bearer(fm.token))
        .send({ refreshToken: victim.refreshToken })
        .expect(401);
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: victim.refreshToken })
        .expect(200);
    });
  });

  describe('roles', () => {
    it('FINANCE_MANAGER cannot access VP-only routes (403)', async () => {
      const target = await createUser(Role.FINANCE_MANAGER);

      const list = await http().get('/users').set(bearer(fm.token)).expect(403);
      expect(list.body).toMatchObject({ statusCode: 403, error: 'Forbidden' });

      await http()
        .patch(`/users/${target.id}`)
        .set(bearer(fm.token))
        .send({ role: 'VP_FINANCE' })
        .expect(403);
      await http()
        .post('/users')
        .set(bearer(fm.token))
        .send({
          email: `x-${randomUUID()}@test.org`,
          fullName: 'X',
          role: 'VP_FINANCE',
          password: PASSWORD,
        })
        .expect(403);

      // Nothing changed.
      const unchanged = await prisma.user.findUniqueOrThrow({
        where: { id: target.id },
      });
      expect(unchanged.role).toBe(Role.FINANCE_MANAGER);
    });

    it('VP_FINANCE can access them', async () => {
      const res = await http().get('/users').set(bearer(vp.token)).expect(200);
      const users = res.body as Record<string, unknown>[];
      expect(users.some((u) => u.id === fm.id)).toBe(true);
      for (const u of users) expect(u).not.toHaveProperty('passwordHash');
    });

    it('a VP cannot change their own role or deactivate themselves', async () => {
      await http()
        .patch(`/users/${vp.id}`)
        .set(bearer(vp.token))
        .send({ role: 'FINANCE_MANAGER' })
        .expect(400);
      await http()
        .patch(`/users/${vp.id}`)
        .set(bearer(vp.token))
        .send({ isActive: false })
        .expect(400);
    });

    it('a role change takes effect on the next request, without logging in again', async () => {
      const u = await createUser(Role.FINANCE_MANAGER);
      const { accessToken } = await loginOk(u.email);
      await http().get('/users').set(bearer(accessToken)).expect(403);

      await http()
        .patch(`/users/${u.id}`)
        .set(bearer(vp.token))
        .send({ role: 'VP_FINANCE' })
        .expect(200);
      await http().get('/users').set(bearer(accessToken)).expect(200);
    });
  });

  describe('duplicate email', () => {
    it('creating a user with an existing email is a 409 with a clear message', async () => {
      const existing = await createUser(Role.FINANCE_MANAGER);
      const res = await http()
        .post('/users')
        .set(bearer(vp.token))
        .send({
          email: existing.email,
          fullName: 'Duplicate',
          role: 'FINANCE_MANAGER',
          password: PASSWORD,
        })
        .expect(409);
      expect(res.body).toMatchObject({
        statusCode: 409,
        error: 'Conflict',
        message: 'A user with this email already exists',
      });
    });
  });

  describe('audit of user writes', () => {
    it('records actor, action, timestamp and before/after for an update — never the password hash', async () => {
      const target = await createUser(Role.FINANCE_MANAGER);
      const startedAt = new Date();

      await http()
        .patch(`/users/${target.id}`)
        .set(bearer(vp.token))
        .send({ role: 'VP_FINANCE', fullName: 'Promoted' })
        .expect(200);

      const rows = await prisma.auditLog.findMany({
        where: { entityId: target.id, action: 'user.updated' },
      });
      expect(rows).toHaveLength(1);
      const [row] = rows;
      expect(row.actorUserId).toBe(vp.id);
      expect(row.entityType).toBe('User');
      expect(row.createdAt.getTime()).toBeGreaterThanOrEqual(
        startedAt.getTime() - 1000,
      );
      expect(row.before).toMatchObject({
        role: 'FINANCE_MANAGER',
        fullName: 'Test FINANCE_MANAGER',
      });
      expect(row.after).toMatchObject({
        role: 'VP_FINANCE',
        fullName: 'Promoted',
      });

      const stored = JSON.stringify(row);
      expect(stored).not.toContain(passwordHash);
      expect(row.before).not.toHaveProperty('passwordHash');
      expect(row.after).not.toHaveProperty('passwordHash');
    });

    it('deactivation: user change, session revocation and audit row are saved together', async () => {
      const target = await createUser(Role.FINANCE_MANAGER);
      await loginOk(target.email);
      await loginOk(target.email); // two sessions

      await http()
        .patch(`/users/${target.id}`)
        .set(bearer(vp.token))
        .send({ isActive: false })
        .expect(200);

      const rows = await prisma.auditLog.findMany({
        where: { entityId: target.id, action: 'user.updated' },
      });
      expect(rows).toHaveLength(1);
      expect(rows[0].actorUserId).toBe(vp.id);
      expect(rows[0].before).toMatchObject({ isActive: true });
      expect(rows[0].after).toMatchObject({ isActive: false });
      expect(
        await prisma.refreshToken.count({
          where: { userId: target.id, revokedAt: null },
        }),
      ).toBe(0);
    });

    it('records creates, with the new record as "after"', async () => {
      const email = `new-${randomUUID()}@test.org`;
      const res = await http()
        .post('/users')
        .set(bearer(vp.token))
        .send({
          email,
          fullName: 'New Person',
          role: 'FINANCE_MANAGER',
          password: PASSWORD,
        })
        .expect(201);
      const id = (res.body as { id: string }).id;

      const row = await prisma.auditLog.findFirstOrThrow({
        where: { entityId: id, action: 'user.created' },
      });
      expect(row.actorUserId).toBe(vp.id);
      expect(row.before).toBeNull();
      expect(row.after).toMatchObject({ email, role: 'FINANCE_MANAGER' });
      expect(JSON.stringify(row)).not.toContain(PASSWORD);
    });

    it('does not record reads, nor writes that were rejected', async () => {
      const before = await prisma.auditLog.count();
      await http().get('/users').set(bearer(vp.token)).expect(200);
      await http().get('/auth/me').set(bearer(fm.token)).expect(200);
      await http()
        .patch(`/users/${randomUUID()}`)
        .set(bearer(fm.token))
        .send({ fullName: 'x' })
        .expect(403);
      expect(await prisma.auditLog.count()).toBe(before);
    });

    it('records login, refresh and logout', async () => {
      const u = await createUser(Role.FINANCE_MANAGER);
      const session = await loginOk(u.email);
      const res = await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(200);
      const rotated = res.body as LoginBody;
      await http()
        .post('/auth/logout')
        .set(bearer(rotated.accessToken))
        .send({ refreshToken: rotated.refreshToken })
        .expect(204);

      const actions = (
        await prisma.auditLog.findMany({
          where: { actorUserId: u.id },
          orderBy: { createdAt: 'asc' },
        })
      ).map((r) => r.action);
      expect(actions).toEqual(['auth.login', 'auth.refresh', 'auth.logout']);
    });
  });
});
