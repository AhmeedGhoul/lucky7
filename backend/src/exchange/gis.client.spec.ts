import { Logger } from '@nestjs/common';
import { FAKE_GIS_TOKEN, FakeGis, fixture } from '../../test/fake-gis';
import { GisApiError } from './gis.client';
import { assertSafeParams, literalQuery, variablesQuery } from './gis.queries';
import { redactSecret } from './redact-secret';

const WINDOW = { from: '2026-11-01', to: '2026-11-08' };

describe('GisClient (recorded responses, never the real API)', () => {
  let gis: FakeGis;
  beforeEach(() => {
    gis = new FakeGis();
    gis.pages.OGX = [fixture('ogx-page-1'), fixture('ogx-page-2')];
    gis.pages.ICX = [fixture('icx-page-1')];
  });

  it('sends the token only in the Authorization header, and values as GraphQL variables', async () => {
    const page = await gis.client().fetchPage('OGX', WINDOW, 2);
    expect(page.totalPages).toBe(2);
    expect(page.data).toHaveLength(2);
    const call = gis.calls[0];
    expect(call.headers.Authorization).toBe(FAKE_GIS_TOKEN);
    expect(call.body.variables).toEqual({
      lc: 1270,
      from: '2026-11-01',
      to: '2026-11-08',
      page: 2,
      perPage: 3000,
    });
    expect(call.body.query).not.toContain('2026-11-01');
    expect(JSON.stringify(call.body)).not.toContain(FAKE_GIS_TOKEN);
  });

  it('OGX asks for person_committee, date_approved and slot start AND end dates', () => {
    const q = variablesQuery('OGX');
    expect(q).toContain('person_committee: $lc');
    expect(q).toContain(
      'date_approved: { from: $from to: $to } sort: date_approved',
    );
    expect(q).toContain('slot { start_date end_date }');
    expect(q).toContain('per_page: $perPage');
  });

  it('ICX asks for opportunity_home_lc, date_realized and experience end', () => {
    const q = variablesQuery('ICX');
    expect(q).toContain('opportunity_home_lc: $lc');
    expect(q).toContain(
      'date_realized: { from: $from to: $to } sort: date_realized',
    );
    expect(q).toContain('experience_end_date');
  });

  it('falls back once to the validated literal query when variables are rejected', async () => {
    gis.rejectVariables = true;
    const client = gis.client();
    const page = await client.fetchPage('ICX', WINDOW, 1);
    expect(page.data).toHaveLength(4);
    expect(client.mode).toBe('literal');
    expect(gis.calls[1].body.variables).toBeUndefined();
    expect(gis.calls[1].body.query).toContain('opportunity_home_lc: 1270');
    expect(gis.calls[1].body.query).toContain(
      'date_realized: { from: "2026-11-01" to: "2026-11-08" }',
    );
    await client.fetchPage('ICX', WINDOW, 1);
    expect(gis.calls).toHaveLength(3); // no more variables attempts
  });

  it('literal queries accept only validated values', () => {
    const ok = {
      lcId: 1270,
      from: '2026-11-01',
      to: '2026-11-08',
      page: 1,
      perPage: 3000,
    };
    expect(() => assertSafeParams(ok)).not.toThrow();
    for (const bad of [
      { ...ok, from: '2026-11-01" } }) { x' },
      { ...ok, to: '2026-02-30' },
      { ...ok, lcId: 1.5 },
      { ...ok, lcId: Number('1270 } x') },
      { ...ok, page: 0 },
    ])
      expect(() => literalQuery('OGX', bad)).toThrow(
        /Invalid GIS query parameter/,
      );
  });

  it('retries 5xx and 429 with backoff, honouring Retry-After, then succeeds', async () => {
    const delays: number[] = [];
    gis.queue(
      'OGX',
      1,
      { status: 502 },
      { status: 429, headers: { 'retry-after': '7' } },
    );
    const page = await gis
      .client({
        sleep: (ms) => (delays.push(ms), Promise.resolve()),
        baseDelayMs: 100,
      })
      .fetchPage('OGX', WINDOW, 1);
    expect(page.data).toHaveLength(3);
    expect(gis.calls).toHaveLength(3);
    expect(delays[0]).toBeGreaterThanOrEqual(100);
    expect(delays[1]).toBeGreaterThanOrEqual(7000);
  });

  it('gives up after the retry limit, and does not retry 4xx', async () => {
    gis.alwaysReply('OGX', 1, { status: 503 });
    await expect(
      gis.client({ maxRetries: 2 }).fetchPage('OGX', WINDOW, 1),
    ).rejects.toThrow('GIS API HTTP 503');
    expect(gis.calls).toHaveLength(3);
    gis.reset();
    gis.alwaysReply('OGX', 1, { status: 401 });
    await expect(gis.client().fetchPage('OGX', WINDOW, 1)).rejects.toThrow(
      'GIS API HTTP 401',
    );
    expect(gis.calls).toHaveLength(1);
  });

  it('times out slow calls and retries them', async () => {
    let n = 0;
    const slow = ((_: unknown, init?: RequestInit) => {
      n++;
      return new Promise((_resolve, reject) =>
        init?.signal?.addEventListener('abort', () =>
          reject(new DOMException('timed out', 'TimeoutError')),
        ),
      );
    }) as typeof fetch;
    await expect(
      gis
        .client({ fetchFn: slow, timeoutMs: 20, maxRetries: 1 })
        .fetchPage('OGX', WINDOW, 1),
    ).rejects.toThrow('GIS API request timed out');
    expect(n).toBe(2);
  });

  it('never puts the token in errors or logs, even when GIS echoes it back', async () => {
    const logs: string[] = [];
    const spies = (['log', 'error', 'warn', 'debug', 'verbose'] as const).map(
      (m) =>
        jest
          .spyOn(Logger.prototype, m)
          .mockImplementation((...a: unknown[]) => {
            logs.push(a.map(String).join(' '));
          }),
    );
    const consoleSpy = jest
      .spyOn(console, 'error')
      .mockImplementation(() => {});
    gis.alwaysReply('OGX', 1, {
      status: 200,
      body: {
        errors: [
          {
            message: `bad token ${FAKE_GIS_TOKEN} Authorization: ${FAKE_GIS_TOKEN}`,
          },
        ],
      },
    });
    const err = (await gis
      .client()
      .fetchPage('OGX', WINDOW, 1)
      .catch((e: unknown) => e)) as GisApiError;
    expect(err).toBeInstanceOf(GisApiError);
    expect(err.message).not.toContain(FAKE_GIS_TOKEN);
    expect(JSON.stringify(err)).not.toContain(FAKE_GIS_TOKEN);
    expect(String(err.stack)).not.toContain(FAKE_GIS_TOKEN);
    expect(logs.join('\n')).not.toContain(FAKE_GIS_TOKEN);
    spies.forEach((s) => s.mockRestore());
    consoleSpy.mockRestore();
  });

  it('redactSecret masks the token and Authorization values', () => {
    expect(redactSecret(`x ${FAKE_GIS_TOKEN} y`, FAKE_GIS_TOKEN)).toBe(
      'x [REDACTED] y',
    );
    expect(redactSecret('"Authorization": "abc123"', undefined)).toBe(
      '"Authorization": "[REDACTED]"',
    );
  });
});
