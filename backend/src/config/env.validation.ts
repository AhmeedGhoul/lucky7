import 'reflect-metadata'; // class-transformer's @Type() needs it; Nest loads it too, but tests may not
import { inspect } from 'node:util';
import { plainToInstance, Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUrl,
  Matches,
  Max,
  Min,
  MinLength,
  ValidateIf,
  validateSync,
} from 'class-validator';

/**
 * Every environment variable the app reads, with its rules.
 * The app refuses to start if one is missing or invalid, instead of failing later at runtime.
 */
export class EnvironmentVariables {
  @IsOptional()
  @IsIn(['development', 'test', 'production'])
  NODE_ENV: string = 'development';

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  PORT: number = 3000;

  @IsString()
  DATABASE_URL: string;

  /** Secret used to sign access tokens. Generate with: openssl rand -base64 48 */
  @IsString()
  @MinLength(32, {
    message: 'JWT_ACCESS_SECRET must be at least 32 characters',
  })
  JWT_ACCESS_SECRET: string;

  /** Access token lifetime in seconds (spec: 15 minutes). */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(60)
  @Max(3600)
  JWT_ACCESS_TTL: number = 900;

  /** Refresh token lifetime in days. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(365)
  REFRESH_TOKEN_TTL_DAYS: number = 30;

  /** Requests allowed per client IP per minute, on every route (login/refresh have their own limits). */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  THROTTLE_LIMIT: number = 300;

  /** POST /auth/refresh calls allowed per client IP per minute. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  REFRESH_LIMIT: number = 10;

  /**
   * Browser origins allowed by CORS, comma-separated. Empty = deny every cross-origin browser call
   * (the mobile app is not a browser and does not need CORS).
   */
  @IsOptional()
  @IsString()
  CORS_ORIGINS: string = '';

  /** Number of reverse proxies in front of the API (0 = none), so req.ip is the real client IP. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(5)
  TRUST_PROXY: number = 0;

  // ── GIS (EXPA) exchange sync. Optional while the sync is off (VP decision V6). ──

  /** Turns the GIS exchange sync on. The EXPA_* variables below are required only when it is on. */
  @IsOptional()
  @Transform(({ value }) => parseBool(value))
  @IsBoolean({ message: 'EXCHANGE_SYNC_ENABLED must be true or false' })
  EXCHANGE_SYNC_ENABLED: boolean = false;

  @ValidateIf(needsExpa('EXPA_API_URL'))
  @IsUrl(
    { require_tld: false, require_protocol: true },
    {
      message:
        'EXPA_API_URL must be a URL (required when EXCHANGE_SYNC_ENABLED=true)',
    },
  )
  EXPA_API_URL?: string;

  /** Secret. Never printed: messages name the variable only, and toJSON/inspect mask it. */
  @ValidateIf(needsExpa('EXPA_API_TOKEN'))
  @IsString({
    message: 'EXPA_API_TOKEN is required when EXCHANGE_SYNC_ENABLED=true',
  })
  @MinLength(20, { message: 'EXPA_API_TOKEN looks too short' })
  EXPA_API_TOKEN?: string;

  @ValidateIf(needsExpa('EXPA_LC_ID'))
  @Type(() => Number)
  @IsInt({
    message:
      'EXPA_LC_ID must be a whole number (required when EXCHANGE_SYNC_ENABLED=true)',
  })
  @Min(1, { message: 'EXPA_LC_ID must be at least 1' })
  EXPA_LC_ID?: number;

  /** Hours re-read before the watermark on each incremental sync (VP §7: overlapping window). */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(720)
  EXCHANGE_SYNC_OVERLAP_HOURS: number = 48;

  /** Timeout of one GIS API call, in milliseconds. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1000)
  @Max(600000)
  EXPA_TIMEOUT_MS: number = 60000;

  // ── S3-compatible object storage for receipts / proof (spec §15, R3). ──
  /** S3 API endpoint, e.g. http://localhost:9000 (RustFS/MinIO) or https://s3.eu-west-3.amazonaws.com. */
  @IsUrl(
    {
      require_tld: false,
      require_protocol: true,
      protocols: ['http', 'https'],
    },
    { message: 'S3_ENDPOINT must be an http(s) URL' },
  )
  S3_ENDPOINT: string;

  /** Base URL put in signed download links when clients reach storage on another address. */
  @IsOptional()
  @ValidateIf((env: EnvironmentVariables) => !!env.S3_PUBLIC_ENDPOINT)
  @IsUrl(
    {
      require_tld: false,
      require_protocol: true,
      protocols: ['http', 'https'],
    },
    { message: 'S3_PUBLIC_ENDPOINT must be an http(s) URL' },
  )
  S3_PUBLIC_ENDPOINT?: string;

  @IsOptional()
  @IsString()
  S3_REGION: string = 'us-east-1';

  @IsString()
  @MinLength(3, { message: 'S3_ACCESS_KEY is required' })
  S3_ACCESS_KEY: string;

  @IsString()
  @MinLength(8, { message: 'S3_SECRET_KEY must be at least 8 characters' })
  S3_SECRET_KEY: string;

  /** Bucket name (S3 rules: 3-63 chars, lowercase letters, digits, dots and dashes). */
  @Matches(/^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$/, {
    message: 'S3_BUCKET must be a valid bucket name (lowercase, 3-63 chars)',
  })
  S3_BUCKET: string;

  @IsOptional()
  @Transform(({ value }) => parseBool(value))
  @IsBoolean({ message: 'S3_FORCE_PATH_STYLE must be true or false' })
  S3_FORCE_PATH_STYLE: boolean = true;

  /** Lifetime of a signed download URL, in seconds (short-lived: 1 to 15 minutes). */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(60)
  @Max(900)
  S3_SIGNED_URL_TTL: number = 300;

  /**
   * Allows Petty Cash as the location of a deposit or withdrawal. Off by VP decision V4:
   * cash moves to and from Petty Cash only through transfers.
   */
  @IsOptional()
  @Transform(({ value }) => parseBool(value))
  @IsBoolean({
    message: 'TREASURY_PETTY_CASH_DEPOSITS_ENABLED must be true or false',
  })
  TREASURY_PETTY_CASH_DEPOSITS_ENABLED: boolean = false;

  /** Masks secrets so logging or serialising the config never prints them. */
  toJSON(): Record<string, unknown> {
    const copy = { ...this } as Record<string, unknown>;
    if (copy.EXPA_API_TOKEN !== undefined) copy.EXPA_API_TOKEN = '***';
    if (copy.S3_SECRET_KEY !== undefined) copy.S3_SECRET_KEY = '***';
    return copy;
  }

  [inspect.custom](): Record<string, unknown> {
    return this.toJSON();
  }
}

/** Reads "true"/"false" from .env. Anything else is left as is, so @IsBoolean rejects it. */
function parseBool(value: unknown): unknown {
  if (value === 'true' || value === true) return true;
  if (value === 'false' || value === false) return false;
  return value;
}

/** An EXPA variable is checked when the sync is on, or whenever it is set. */
function needsExpa(key: keyof EnvironmentVariables) {
  return (env: EnvironmentVariables) =>
    env.EXCHANGE_SYNC_ENABLED === true ||
    (env[key] !== undefined && env[key] !== '');
}

/** The placeholder shipped in .env.example: must never sign tokens in production. */
export const EXAMPLE_JWT_SECRET =
  'change-me-to-a-long-random-secret-of-at-least-32-chars';
const MIN_DISTINCT_SECRET_CHARS = 10;

/** Extra rules that only apply in production. Returns the problems found. */
function productionProblems(env: EnvironmentVariables): string[] {
  if (env.NODE_ENV !== 'production') return [];
  const problems: string[] = [];
  const secret = env.JWT_ACCESS_SECRET ?? '';
  if (secret === EXAMPLE_JWT_SECRET || /change-me/i.test(secret)) {
    problems.push(
      'JWT_ACCESS_SECRET is the .env.example placeholder; generate one with: openssl rand -base64 48',
    );
  } else if (new Set(secret).size < MIN_DISTINCT_SECRET_CHARS) {
    problems.push(
      'JWT_ACCESS_SECRET looks too simple (too few distinct characters); generate one with: openssl rand -base64 48',
    );
  }
  if (/change-me/i.test(env.S3_SECRET_KEY ?? '')) {
    problems.push(
      'S3_SECRET_KEY is the .env.example placeholder; set the real storage secret',
    );
  }
  return problems;
}

export function validateEnv(
  config: Record<string, unknown>,
): EnvironmentVariables {
  const env = plainToInstance(EnvironmentVariables, config, {
    enableImplicitConversion: false,
  });
  const errors = validateSync(env, { skipMissingProperties: false });
  const messages = [
    ...errors.flatMap((e) => Object.values(e.constraints ?? {})),
    ...(errors.length === 0 ? productionProblems(env) : []),
  ];
  if (messages.length > 0) {
    throw new Error(
      `Invalid environment configuration:\n- ${messages.join('\n- ')}`,
    );
  }
  return env;
}
