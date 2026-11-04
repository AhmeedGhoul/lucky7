import 'reflect-metadata'; // class-transformer's @Type() needs it; Nest loads it too, but tests may not
import { plainToInstance, Type } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Max,
  Min,
  MinLength,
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
