// Must stay the first import (sets env before AppModule loads).
import {
  ALLOWED_ORIGIN,
  GLOBAL_LIMIT,
  REFRESH_LIMIT,
  savedEnv,
} from './security-env';
import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';

/** Review issues H3 + H4: global rate limit, refresh limit, security headers, CORS deny-by-default. */

describe('HTTP security (e2e)', () => {
  let app: INestApplication<App>;
  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await app.close();
    process.env = savedEnv;
  });

  it('sends helmet security headers', async () => {
    const res = await http().get('/health').expect(200);
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['x-frame-options']).toBeDefined();
    expect(res.headers['x-powered-by']).toBeUndefined();
  });

  it('CORS: unknown origins get no allow-origin header; listed origins do', async () => {
    const evil = await http()
      .get('/health')
      .set('Origin', 'https://evil.example');
    expect(evil.headers['access-control-allow-origin']).toBeUndefined();

    const ok = await http().get('/health').set('Origin', ALLOWED_ORIGIN);
    expect(ok.headers['access-control-allow-origin']).toBe(ALLOWED_ORIGIN);
  });

  it(`refresh is limited to ${REFRESH_LIMIT} calls per minute per IP (429 after)`, async () => {
    for (let i = 0; i < REFRESH_LIMIT; i++)
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: 'not-a-real-token' })
        .expect(401);
    await http()
      .post('/auth/refresh')
      .send({ refreshToken: 'not-a-real-token' })
      .expect(429);
  });

  it(`every other route is limited to ${GLOBAL_LIMIT} requests per minute per IP`, async () => {
    for (let i = 0; i < GLOBAL_LIMIT; i++)
      await http().get('/transactions').expect(401); // throttled before auth
    await http().get('/transactions').expect(429);
  });

  it('health checks are never throttled', async () => {
    for (let i = 0; i < GLOBAL_LIMIT + 2; i++)
      await http().get('/health').expect(200);
  });
});
