import { Prisma } from '@prisma/client';

/** Keys whose values must never reach the audit log. Compared case-insensitively. */
const SECRET_KEYS = new Set([
  'password',
  'passwordhash',
  'newpassword',
  'refreshtoken',
  'accesstoken',
  'tokenhash',
]);

const REDACTED = '[REDACTED]';

/**
 * Turns any value into plain JSON that is safe to store in the audit log:
 * - secrets (passwords, tokens, hashes) are replaced with "[REDACTED]", at any depth;
 * - Decimal -> string ("100.000"), Date -> ISO string (via JSON.stringify's toJSON).
 */
export function redact(value: unknown): Prisma.InputJsonValue | undefined {
  if (value === undefined) return undefined;
  const json = JSON.stringify(value, (key, v: unknown) =>
    key && SECRET_KEYS.has(key.toLowerCase()) ? REDACTED : v,
  );
  return json === undefined
    ? undefined
    : (JSON.parse(json) as Prisma.InputJsonValue);
}
