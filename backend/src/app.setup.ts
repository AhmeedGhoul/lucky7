import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Express } from 'express';
import helmet from 'helmet';
import { AllExceptionsFilter } from './common/filters/all-exceptions.filter';

/**
 * Global app configuration, shared by main.ts and the e2e tests
 * so tests run against exactly the same setup as production.
 */
export function configureApp(app: INestApplication): void {
  const config = app.get(ConfigService);

  // Behind N reverse proxies, take the client IP from X-Forwarded-For (rate limits, audit IPs).
  const hops = config.get<number>('TRUST_PROXY', 0);
  if (hops > 0)
    (app.getHttpAdapter().getInstance() as Express).set('trust proxy', hops);

  app.use(helmet()); // standard security headers
  // CORS deny by default: only listed browser origins may call the API.
  const origins = config
    .get<string>('CORS_ORIGINS', '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  app.enableCors({ origin: origins.length > 0 ? origins : false });

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true, // strip properties that have no validation decorator
      forbidNonWhitelisted: true, // ...and reject requests that send them
      transform: true, // turn plain JSON into DTO class instances
    }),
  );
  app.useGlobalFilters(new AllExceptionsFilter());
  app.enableShutdownHooks();
}
