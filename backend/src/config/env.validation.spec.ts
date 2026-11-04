import { validateEnv } from './env.validation';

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
});
