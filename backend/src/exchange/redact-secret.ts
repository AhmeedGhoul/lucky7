/**
 * Removes a secret (the GIS API token) from any text before it is logged, stored or returned.
 * Also masks anything that looks like an Authorization header value.
 */
export function redactSecret(text: string, secret: string | undefined): string {
  let out = text;
  if (secret && secret.length > 0) out = out.split(secret).join('[REDACTED]');
  return out.replace(
    /(authorization["']?\s*[:=]\s*["']?)[^\s"',}]+/gi,
    '$1[REDACTED]',
  );
}
