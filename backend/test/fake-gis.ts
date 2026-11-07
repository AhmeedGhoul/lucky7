import { ExchangeDirection } from '@prisma/client';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  FetchFn,
  GisClient,
  GisClientConfig,
} from '../src/exchange/gis.client';

/**
 * A stand-in for the GIS GraphQL API, replaying recorded responses from test/fixtures/gis.
 * Tests never call the real API.
 */
export const FAKE_GIS_TOKEN = 'fake-gis-token-NEVER-LOG-3b8e1f9a7c5d';
export const FAKE_GIS_URL = 'http://gis.test.invalid/graphql';

export function fixture(name: string): Record<string, unknown> {
  return JSON.parse(
    readFileSync(join(__dirname, 'fixtures', 'gis', `${name}.json`), 'utf8'),
  ) as Record<string, unknown>;
}

export interface RecordedCall {
  stream: ExchangeDirection;
  page: number;
  headers: Record<string, string>;
  body: { query: string; variables?: Record<string, unknown> };
}

type Reply = {
  status: number;
  body?: unknown;
  headers?: Record<string, string>;
};

export class FakeGis {
  readonly calls: RecordedCall[] = [];
  /** Page replies per stream, page 1 first. Missing pages answer with an empty page. */
  pages: Record<ExchangeDirection, unknown[]> = { OGX: [], ICX: [] };
  /** One-shot replies that win over `pages`, consumed in order: "OGX:2" -> [reply, ...]. */
  private readonly queued = new Map<string, Reply[]>();
  /** Replies for every call to "OGX:2" (e.g. a page that always fails). */
  private readonly always = new Map<string, Reply>();
  rejectVariables = false;

  queue(stream: ExchangeDirection, page: number, ...replies: Reply[]): void {
    const key = `${stream}:${page}`;
    this.queued.set(key, [...(this.queued.get(key) ?? []), ...replies]);
  }

  alwaysReply(
    stream: ExchangeDirection,
    page: number,
    reply: Reply | null,
  ): void {
    if (reply) this.always.set(`${stream}:${page}`, reply);
    else this.always.delete(`${stream}:${page}`);
  }

  reset(): void {
    this.calls.length = 0;
    this.queued.clear();
    this.always.clear();
    this.rejectVariables = false;
  }

  readonly fetch: FetchFn = (
    _url: string | URL | Request,
    init?: RequestInit,
  ) => {
    const body = JSON.parse(
      typeof init?.body === 'string' ? init.body : '{}',
    ) as RecordedCall['body'];
    const stream: ExchangeDirection = body.query.includes('person_committee')
      ? 'OGX'
      : 'ICX';
    const page = body.variables
      ? Number(body.variables.page)
      : Number(/page: (\d+)/.exec(body.query)?.[1]);
    this.calls.push({
      stream,
      page,
      headers: { ...(init?.headers as Record<string, string>) },
      body,
    });
    const key = `${stream}:${page}`;
    let reply: Reply | undefined =
      this.queued.get(key)?.shift() ?? this.always.get(key);
    if (!reply && this.rejectVariables && body.variables)
      reply = { status: 200, body: fixture('variables-rejected') };
    reply ??= {
      status: 200,
      body: this.pages[stream][page - 1] ?? fixture('empty'),
    };
    return Promise.resolve(
      new Response(reply.body === undefined ? '' : JSON.stringify(reply.body), {
        status: reply.status,
        headers: { 'content-type': 'application/json', ...reply.headers },
      }),
    );
  };

  client(overrides: Partial<GisClientConfig> = {}): GisClient {
    return new GisClient({
      url: FAKE_GIS_URL,
      token: FAKE_GIS_TOKEN,
      lcId: 1270,
      timeoutMs: 5000,
      fetchFn: this.fetch,
      sleep: () => Promise.resolve(),
      ...overrides,
    });
  }
}
