import { Prisma } from '@prisma/client';
import { redact } from './redact';

describe('redact', () => {
  it('replaces secrets at any depth, case-insensitively', () => {
    const out = redact({
      email: 'a@b.c',
      passwordHash: '$2b$12$abc',
      nested: {
        refreshToken: 'r',
        AccessToken: 'a',
        list: [{ password: 'p' }],
      },
    });
    expect(out).toEqual({
      email: 'a@b.c',
      passwordHash: '[REDACTED]',
      nested: {
        refreshToken: '[REDACTED]',
        AccessToken: '[REDACTED]',
        list: [{ password: '[REDACTED]' }],
      },
    });
  });

  it('stores money as exact decimal strings and dates as ISO strings', () => {
    const out = redact({
      amount: new Prisma.Decimal('100.500'),
      at: new Date('2026-11-04T10:00:00.000Z'),
    });
    expect(out).toEqual({ amount: '100.5', at: '2026-11-04T10:00:00.000Z' });
  });

  it('passes undefined through', () => {
    expect(redact(undefined)).toBeUndefined();
  });
});
