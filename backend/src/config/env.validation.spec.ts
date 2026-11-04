import { EXAMPLE_JWT_SECRET, validateEnv } from './env.validation';

const base = {
  DATABASE_URL: 'postgresql://x',
  JWT_ACCESS_SECRET: 'x'.repeat(32),
};

describe('validateEnv', () => {
  it('accepts a valid config and applies defaults (15-minute access token)', () => {
    const env = validateEnv(base);
    expect(env.JWT_ACCESS_TTL).toBe(900);
    expect(env.REFRESH_TOKEN_TTL_DAYS).toBe(30);
  });

  it('refuses to start without a JWT secret', () => {
    expect(() => validateEnv({ DATABASE_URL: 'postgresql://x' })).toThrow(
      /JWT_ACCESS_SECRET/,
    );
  });

  it('refuses a short JWT secret', () => {
    expect(() => validateEnv({ ...base, JWT_ACCESS_SECRET: 'short' })).toThrow(
      /at least 32/,
    );
  });

  it('parses numbers from strings, as they come from .env', () => {
    expect(validateEnv({ ...base, JWT_ACCESS_TTL: '600' }).JWT_ACCESS_TTL).toBe(
      600,
    );
  });

  describe('production', () => {
    const prod = { ...base, NODE_ENV: 'production' };

    it('refuses the .env.example placeholder secret', () => {
      expect(() =>
        validateEnv({ ...prod, JWT_ACCESS_SECRET: EXAMPLE_JWT_SECRET }),
      ).toThrow(/placeholder/);
    });

    it('refuses a long but trivial secret', () => {
      expect(() => validateEnv(prod)).toThrow(/too simple/); // 'x' * 32
    });

    it('accepts a random secret', () => {
      const secret = 'Zr8kQ2vN7pLx4WmT9bYc3HsJ6dFg1AeU0oRiVnKq';
      expect(validateEnv({ ...prod, JWT_ACCESS_SECRET: secret }).NODE_ENV).toBe(
        'production',
      );
    });
  });

  it('accepts the placeholder outside production (local dev)', () => {
    expect(() =>
      validateEnv({ ...base, JWT_ACCESS_SECRET: EXAMPLE_JWT_SECRET }),
    ).not.toThrow();
  });

  it('defaults: CORS denied, no proxy trusted', () => {
    const env = validateEnv(base);
    expect(env.CORS_ORIGINS).toBe('');
    expect(env.TRUST_PROXY).toBe(0);
  });
});
