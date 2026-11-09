import { inspect } from 'node:util';
import { EXAMPLE_JWT_SECRET, validateEnv } from './env.validation';

const base = {
  DATABASE_URL: 'postgresql://x',
  JWT_ACCESS_SECRET: 'x'.repeat(32),
  S3_ENDPOINT: 'http://localhost:9000',
  S3_ACCESS_KEY: 'storage-user',
  S3_SECRET_KEY: 'fake-s3-secret-NEVER-LOG-91c2',
  S3_BUCKET: 'finbardo-attachments',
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

  describe('GIS exchange sync (EXPA_*)', () => {
    const FAKE_TOKEN = 'FAKE-TOKEN-do-not-print-7f3a9c2e1b';
    const expa = {
      EXPA_API_URL: 'https://gis-api.aiesec.org/graphql',
      EXPA_API_TOKEN: FAKE_TOKEN,
      EXPA_LC_ID: '1270',
    };

    it('is optional while the sync is off', () => {
      const env = validateEnv(base);
      expect(env.EXCHANGE_SYNC_ENABLED).toBe(false);
      expect(env.EXPA_API_TOKEN).toBeUndefined();
    });

    it('accepts a full config with the sync on, parsing strings', () => {
      const env = validateEnv({
        ...base,
        ...expa,
        EXCHANGE_SYNC_ENABLED: 'true',
      });
      expect(env.EXCHANGE_SYNC_ENABLED).toBe(true);
      expect(env.EXPA_LC_ID).toBe(1270);
    });

    it.each(['EXPA_API_URL', 'EXPA_API_TOKEN', 'EXPA_LC_ID'])(
      'requires %s when the sync is on',
      (key) => {
        const cfg: Record<string, unknown> = {
          ...base,
          ...expa,
          EXCHANGE_SYNC_ENABLED: 'true',
        };
        delete cfg[key];
        expect(() => validateEnv(cfg)).toThrow(new RegExp(key));
      },
    );

    it('checks values that are set even while the sync is off', () => {
      expect(() =>
        validateEnv({ ...base, ...expa, EXPA_API_URL: 'not a url' }),
      ).toThrow(/EXPA_API_URL/);
      expect(() =>
        validateEnv({ ...base, ...expa, EXPA_LC_ID: 'abc' }),
      ).toThrow(/EXPA_LC_ID/);
    });

    it('overlap and timeout have safe defaults and limits', () => {
      const env = validateEnv(base);
      expect(env.EXCHANGE_SYNC_OVERLAP_HOURS).toBe(48);
      expect(env.EXPA_TIMEOUT_MS).toBe(60000);
      expect(
        validateEnv({ ...base, EXCHANGE_SYNC_OVERLAP_HOURS: '72' })
          .EXCHANGE_SYNC_OVERLAP_HOURS,
      ).toBe(72);
      expect(() =>
        validateEnv({ ...base, EXCHANGE_SYNC_OVERLAP_HOURS: '0' }),
      ).toThrow(/EXCHANGE_SYNC_OVERLAP_HOURS/);
      expect(() => validateEnv({ ...base, EXPA_TIMEOUT_MS: '10' })).toThrow(
        /EXPA_TIMEOUT_MS/,
      );
    });

    it('refuses a flag that is not true/false', () => {
      expect(() =>
        validateEnv({ ...base, EXCHANGE_SYNC_ENABLED: 'yes' }),
      ).toThrow(/EXCHANGE_SYNC_ENABLED/);
    });

    it('never prints the token in errors, JSON or logs', () => {
      let message = '';
      try {
        validateEnv({
          ...base,
          ...expa,
          EXCHANGE_SYNC_ENABLED: 'true',
          EXPA_API_URL: 'bad',
          EXPA_LC_ID: 'bad',
          EXPA_API_TOKEN: FAKE_TOKEN.slice(0, 10), // too short: its own error
        });
      } catch (e) {
        message = (e as Error).message;
      }
      expect(message).toMatch(/EXPA_API_TOKEN/);
      expect(message).not.toContain(FAKE_TOKEN.slice(0, 10));

      const env = validateEnv({ ...base, ...expa });
      expect(env.EXPA_API_TOKEN).toBe(FAKE_TOKEN); // still readable by code
      expect(JSON.stringify(env)).not.toContain(FAKE_TOKEN);
      expect(inspect(env)).not.toContain(FAKE_TOKEN);
      expect(`${JSON.stringify({ env })}`).toContain('***');
    });
  });

  describe('TREASURY_PETTY_CASH_DEPOSITS_ENABLED', () => {
    it('defaults to off (VP decision V4) and parses "true"', () => {
      expect(validateEnv(base).TREASURY_PETTY_CASH_DEPOSITS_ENABLED).toBe(
        false,
      );
      expect(
        validateEnv({ ...base, TREASURY_PETTY_CASH_DEPOSITS_ENABLED: 'true' })
          .TREASURY_PETTY_CASH_DEPOSITS_ENABLED,
      ).toBe(true);
    });
  });

  describe('S3 storage (receipts, R3)', () => {
    it('applies defaults: path style on, 5-minute signed URLs', () => {
      const env = validateEnv(base);
      expect(env.S3_FORCE_PATH_STYLE).toBe(true);
      expect(env.S3_SIGNED_URL_TTL).toBe(300);
      expect(env.S3_REGION).toBe('us-east-1');
    });

    it.each(['S3_ENDPOINT', 'S3_ACCESS_KEY', 'S3_SECRET_KEY', 'S3_BUCKET'])(
      'refuses to start without %s',
      (key) => {
        const env: Record<string, unknown> = { ...base };
        delete env[key];
        expect(() => validateEnv(env)).toThrow(new RegExp(key));
      },
    );

    it('refuses a bad bucket name, a non-URL endpoint and a long URL lifetime', () => {
      expect(() => validateEnv({ ...base, S3_BUCKET: 'Bad_Bucket' })).toThrow(
        /S3_BUCKET/,
      );
      expect(() => validateEnv({ ...base, S3_ENDPOINT: 'localhost' })).toThrow(
        /S3_ENDPOINT/,
      );
      expect(() => validateEnv({ ...base, S3_SIGNED_URL_TTL: '3600' })).toThrow(
        /S3_SIGNED_URL_TTL/,
      );
    });

    it('never prints the S3 secret key', () => {
      const env = validateEnv(base);
      expect(JSON.stringify(env)).not.toContain(base.S3_SECRET_KEY);
      expect(inspect(env)).not.toContain(base.S3_SECRET_KEY);
    });

    it('refuses the .env.example placeholder secret in production', () => {
      expect(() =>
        validateEnv({
          ...base,
          NODE_ENV: 'production',
          JWT_ACCESS_SECRET: 'Zq8#kLm2!pRt5$wXy7&bNc4^vHj9*sDf',
          S3_SECRET_KEY: 'change-me-storage-secret-min-8-chars',
        }),
      ).toThrow(/S3_SECRET_KEY/);
    });
  });
});
