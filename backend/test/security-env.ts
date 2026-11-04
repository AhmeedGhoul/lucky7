/**
 * Imported FIRST by security.e2e-spec.ts: sets low limits before AppModule (and its
 * ConfigModule) is loaded. test-env.ts sets them very high for every other suite.
 */
export const GLOBAL_LIMIT = 5;
export const REFRESH_LIMIT = 3;
export const ALLOWED_ORIGIN = 'https://admin.finbardo.test';

export const savedEnv = { ...process.env };
process.env.THROTTLE_LIMIT = String(GLOBAL_LIMIT);
process.env.REFRESH_LIMIT = String(REFRESH_LIMIT);
process.env.CORS_ORIGINS = ALLOWED_ORIGIN;
