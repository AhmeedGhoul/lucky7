import { ExchangeDirection } from '@prisma/client';
import { GisApplication, GisPage } from './gis.types';
import {
  acceptedLiteralQuery,
  acceptedVariablesQuery,
  literalQuery,
  QueryParams,
  variablesQuery,
  assertSafeParams,
} from './gis.queries';
import { redactSecret } from './redact-secret';
import { SyncWindow } from './window';

export const GIS_PER_PAGE = 3000;

export type FetchFn = typeof fetch;

export interface GisClientConfig {
  url: string;
  /** Secret. Used only in the Authorization header; never logged, stored or put in errors. */
  token: string;
  lcId: number;
  timeoutMs: number;
  perPage?: number;
  maxRetries?: number;
  baseDelayMs?: number;
  fetchFn?: FetchFn;
  sleep?: (ms: number) => Promise<void>;
}

/** An error safe to log and store: its message never contains the token. */
export class GisApiError extends Error {
  constructor(
    message: string,
    readonly status: number | null,
    readonly retryable: boolean,
  ) {
    super(message);
    this.name = 'GisApiError';
  }
}

export type QueryMode = 'variables' | 'literal';

/**
 * Talks to the GIS GraphQL API. Timeout per call; retries with exponential backoff on
 * 5xx, 429 and network errors (honours Retry-After). Prefers GraphQL variables; if the
 * API rejects them, switches once to the validated literal query and keeps that mode.
 */
export class GisClient {
  private queryMode: QueryMode = 'variables';
  private readonly fetchFn: FetchFn;
  private readonly sleep: (ms: number) => Promise<void>;
  readonly perPage: number;

  constructor(private readonly cfg: GisClientConfig) {
    this.fetchFn = cfg.fetchFn ?? fetch;
    this.sleep =
      cfg.sleep ?? ((ms) => new Promise((resolve) => setTimeout(resolve, ms)));
    this.perPage = cfg.perPage ?? GIS_PER_PAGE;
  }

  get mode(): QueryMode {
    return this.queryMode;
  }

  async fetchPage(
    stream: ExchangeDirection,
    window: SyncWindow,
    page: number,
  ): Promise<GisPage> {
    const params: QueryParams = {
      lcId: this.cfg.lcId,
      from: window.from,
      to: window.to,
      page,
      perPage: this.perPage,
    };
    assertSafeParams(params);
    if (this.queryMode === 'variables') {
      const body = await this.post({
        query: variablesQuery(stream),
        variables: {
          lc: params.lcId,
          from: params.from,
          to: params.to,
          page: params.page,
          perPage: params.perPage,
        },
      });
      if (!rejectsVariables(body)) return this.toPage(body);
      this.queryMode = 'literal';
    }
    return this.toPage(
      await this.post({ query: literalQuery(stream, params) }),
    );
  }

  /** V35/V37: one page of the OGX forecast, accepted by host in [window] (the current month). */
  async fetchAcceptedPage(window: SyncWindow, page: number): Promise<GisPage> {
    const params: QueryParams = {
      lcId: this.cfg.lcId,
      from: window.from,
      to: window.to,
      page,
      perPage: this.perPage,
    };
    assertSafeParams(params);
    if (this.queryMode === 'variables') {
      const body = await this.post({
        query: acceptedVariablesQuery(),
        variables: {
          lc: params.lcId,
          from: params.from,
          to: params.to,
          page,
          perPage: params.perPage,
        },
      });
      if (!rejectsVariables(body)) return this.toPage(body);
      this.queryMode = 'literal';
    }
    return this.toPage(
      await this.post({ query: acceptedLiteralQuery(params) }),
    );
  }

  /** POST with timeout and retries. Returns the parsed JSON body of a 2xx response. */
  private async post(payload: unknown): Promise<unknown> {
    const maxRetries = this.cfg.maxRetries ?? 4;
    const base = this.cfg.baseDelayMs ?? 1000;
    for (let attempt = 0; ; attempt++) {
      let error: GisApiError;
      let retryAfterMs: number | null = null;
      try {
        const res = await this.fetchFn(this.cfg.url, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Accept: 'application/json',
            Authorization: this.cfg.token,
          },
          body: JSON.stringify(payload),
          signal: AbortSignal.timeout(this.cfg.timeoutMs),
        });
        // 400 is how some GraphQL servers report a query they reject (e.g. our variables).
        if (res.ok || res.status === 400) return await this.readJson(res);
        const retryable = res.status === 429 || res.status >= 500;
        retryAfterMs = parseRetryAfter(res.headers.get('retry-after'));
        error = new GisApiError(
          `GIS API HTTP ${res.status}`,
          res.status,
          retryable,
        );
      } catch (e) {
        if (e instanceof GisApiError) throw e;
        const raw = (e as { name?: unknown } | null)?.name;
        const name = typeof raw === 'string' ? raw : 'Error';
        const timeout = name === 'TimeoutError' || name === 'AbortError';
        error = new GisApiError(
          timeout
            ? 'GIS API request timed out'
            : `GIS API request failed (${name})`,
          null,
          true,
        );
      }
      if (!error.retryable || attempt >= maxRetries) throw error;
      const backoff = Math.min(base * 2 ** attempt, 30_000);
      const jitter = Math.floor(Math.random() * (base / 2));
      await this.sleep(Math.max(retryAfterMs ?? 0, backoff + jitter));
    }
  }

  private async readJson(res: Response): Promise<unknown> {
    try {
      return await res.json();
    } catch {
      throw new GisApiError('GIS API returned invalid JSON', res.status, false);
    }
  }

  private toPage(body: unknown): GisPage {
    const b = body as {
      data?: {
        allOpportunityApplication?: {
          data?: unknown;
          paging?: { total_pages?: unknown };
        } | null;
      } | null;
      errors?: { message?: unknown }[];
    };
    const result = b?.data?.allOpportunityApplication;
    if (!result) {
      const first = Array.isArray(b?.errors) ? b.errors[0]?.message : undefined;
      const msg =
        typeof first === 'string'
          ? redactSecret(first, this.cfg.token).slice(0, 200)
          : 'no data';
      throw new GisApiError(`GIS API error: ${msg}`, 200, false);
    }
    const totalPages = Number(result.paging?.total_pages ?? 0);
    if (
      !Array.isArray(result.data) ||
      !Number.isInteger(totalPages) ||
      totalPages < 0
    )
      throw new GisApiError('GIS API returned an unexpected shape', 200, false);
    return { data: result.data as GisApplication[], totalPages };
  }
}

/** A GraphQL validation error about our variables (as opposed to a real failure). */
function rejectsVariables(body: unknown): boolean {
  const b = body as { data?: unknown; errors?: { message?: unknown }[] };
  if (!Array.isArray(b?.errors) || b.errors.length === 0) return false;
  const hasData = !!(b.data as { allOpportunityApplication?: unknown } | null)
    ?.allOpportunityApplication;
  return (
    !hasData &&
    b.errors.some(
      (e) =>
        typeof e.message === 'string' &&
        /variable|\$\w+|type mismatch|expected type/i.test(e.message),
    )
  );
}

function parseRetryAfter(value: string | null): number | null {
  if (!value) return null;
  const s = Number(value);
  if (Number.isFinite(s) && s >= 0) return Math.min(s * 1000, 60_000);
  const at = Date.parse(value);
  return Number.isNaN(at)
    ? null
    : Math.min(Math.max(at - Date.now(), 0), 60_000);
}
