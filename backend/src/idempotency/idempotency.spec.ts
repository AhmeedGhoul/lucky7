import { isValidKey, requestHash, stableJson } from './idempotency';
import { assertVersion, parseIfMatch } from '../common/stale-version';

describe('V29 idempotency helpers', () => {
  it('accepts UUID keys and refuses short or unsafe ones', () => {
    expect(isValidKey('3f1c2b9e-7d4a-4c1e-9b2f-0a1b2c3d4e5f')).toBe(true);
    expect(isValidKey('short')).toBe(false);
    expect(isValidKey('has space in it')).toBe(false);
    expect(isValidKey('x'.repeat(101))).toBe(false);
  });

  it('hashes the same body the same way whatever the key order', () => {
    expect(stableJson({ b: 1, a: { d: '2.500', c: [1, 2] } })).toBe(
      stableJson({ a: { c: [1, 2], d: '2.500' }, b: 1 }),
    );
    expect(requestHash('POST', '/t', { a: 1, b: 2 })).toBe(
      requestHash('POST', '/t', { b: 2, a: 1 }),
    );
  });

  it('a different amount, path or method is a different request', () => {
    const base = requestHash('POST', '/transactions', { amount: '10.000' });
    expect(requestHash('POST', '/transactions', { amount: '10.001' })).not.toBe(
      base,
    );
    expect(requestHash('POST', '/todos', { amount: '10.000' })).not.toBe(base);
    expect(
      requestHash('PATCH', '/transactions', { amount: '10.000' }),
    ).not.toBe(base);
  });
});

describe('V29 If-Match', () => {
  const v = '2026-11-15T10:00:00.123Z';

  it('reads the updatedAt with or without quotes; absent or * means no check', () => {
    expect(parseIfMatch(v)?.toISOString()).toBe(v);
    expect(parseIfMatch(`"${v}"`)?.toISOString()).toBe(v);
    expect(parseIfMatch(`W/"${v}"`)?.toISOString()).toBe(v);
    expect(parseIfMatch(undefined)).toBeUndefined();
    expect(parseIfMatch('*')).toBeUndefined();
  });

  it('refuses a value that is not a date', () => {
    expect(() => parseIfMatch('yesterday')).toThrow();
  });

  it('only the exact version passes', () => {
    expect(() => assertVersion(new Date(v), new Date(v))).not.toThrow();
    expect(() => assertVersion(new Date(v), undefined)).not.toThrow();
    expect(() =>
      assertVersion(new Date('2026-11-15T10:00:01.000Z'), new Date(v)),
    ).toThrow(/changed by someone else/);
  });
});
