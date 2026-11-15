import { createHash } from 'node:crypto';

/** Header the phone's outbox sends with every queued write (V29). */
export const IDEMPOTENCY_HEADER = 'idempotency-key';

/** Error code of a 409 that only means "the first copy is still running: send it again later". */
export const IN_PROGRESS = 'IDEMPOTENCY_IN_PROGRESS';

/** Header set on a response that was answered from a stored result. */
export const REPLAYED_HEADER = 'Idempotent-Replayed';

/** The outbox uses UUIDs; anything printable and short is accepted. */
const KEY_RE = /^[A-Za-z0-9._:-]{8,100}$/;

export function isValidKey(key: string): boolean {
  return KEY_RE.test(key);
}

/**
 * An earlier attempt still marked "in progress" after this long is treated as interrupted
 * (server restart mid-request) and may run again.
 */
export const STALE_AFTER_MS = 60_000;

/** Stored keys are kept this long; the phone never retries older changes. */
export const RETENTION_DAYS = 30;

/** Keys the same request by method, path and body, so a key reused for a different change is refused. */
export function requestHash(
  method: string,
  path: string,
  body: unknown,
): string {
  return createHash('sha256')
    .update(`${method} ${path}\n${stableJson(body ?? null)}`)
    .digest('hex');
}

/** JSON with object keys sorted, so the same body always gives the same hash. */
export function stableJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableJson).join(',')}]`;
  if (value !== null && typeof value === 'object') {
    const obj = value as Record<string, unknown>;
    return `{${Object.keys(obj)
      .filter((k) => obj[k] !== undefined)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${stableJson(obj[k])}`)
      .join(',')}}`;
  }
  return JSON.stringify(value) ?? 'null';
}
