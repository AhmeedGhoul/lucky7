import {
  BadRequestException,
  CallHandler,
  ConflictException,
  ExecutionContext,
  Injectable,
  NestInterceptor,
  UnprocessableEntityException,
} from '@nestjs/common';
import { IdempotencyStatus, Prisma } from '@prisma/client';
import type { Response } from 'express';
import { catchError, from, Observable, of, switchMap, throwError } from 'rxjs';
import type { AuthenticatedRequest } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { PrismaService } from '../prisma/prisma.service';
import {
  IDEMPOTENCY_HEADER,
  isValidKey,
  IN_PROGRESS,
  REPLAYED_HEADER,
  requestHash,
  RETENTION_DAYS,
  STALE_AFTER_MS,
} from './idempotency';

const PURGE_EVERY_MS = 60 * 60_000;

const WRITE_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);

/**
 * V29: makes a write safe to send again. When a signed-in user sends `Idempotency-Key`, the first
 * request with that key runs normally and its answer is stored; the same request sent again (the
 * phone lost the answer) gets the stored answer and runs nothing, so nothing is saved, posted to
 * the ledger or audited twice. Registered before the audit interceptor so a replay is never audited.
 *
 * - The same key with a different method, path or body is refused (422).
 * - While the first attempt is still running, a second one is told to retry (409).
 * - A refused or failed write keeps no key, so the corrected change can be sent with it again.
 * - Requests without the header behave exactly as before.
 */
@Injectable()
export class IdempotencyInterceptor implements NestInterceptor {
  private lastPurge = 0;

  constructor(
    private readonly prisma: PrismaService,
    private readonly clock: Clock,
  ) {}

  async intercept(
    context: ExecutionContext,
    next: CallHandler,
  ): Promise<Observable<unknown>> {
    if (context.getType() !== 'http') return next.handle();
    const http = context.switchToHttp();
    const request = http.getRequest<AuthenticatedRequest>();
    const raw = request.headers[IDEMPOTENCY_HEADER];
    const key = Array.isArray(raw) ? raw[0] : raw;
    const userId = request.user?.id;
    if (!key || !userId || !WRITE_METHODS.has(request.method)) {
      return next.handle();
    }
    if (!isValidKey(key)) {
      throw new BadRequestException(
        'Idempotency-Key must be 8 to 100 letters, digits or . _ : -',
      );
    }

    const path = request.originalUrl.split('?')[0];
    // Multipart bodies are parsed later (by the route's upload interceptor): only method and path count.
    const hash = requestHash(
      request.method,
      path,
      request.is('multipart/form-data') ? null : request.body,
    );

    await this.purgeOld();
    const replay = await this.claim(userId, key, request.method, path, hash);
    if (replay) {
      const response = http.getResponse<Response>();
      response.setHeader(REPLAYED_HEADER, 'true');
      if (replay.status) response.status(replay.status);
      return of(replay.body ?? undefined);
    }

    const id = { userId_key: { userId, key } };
    return next.handle().pipe(
      switchMap((result: unknown) =>
        from(
          this.prisma.idempotencyKey
            .update({
              where: id,
              data: {
                status: IdempotencyStatus.COMPLETED,
                responseStatus: http.getResponse<Response>().statusCode,
                responseBody: toJson(result),
                completedAt: this.clock.now(),
              },
            })
            .then(() => result),
        ),
      ),
      catchError((err: unknown) =>
        from(
          this.prisma.idempotencyKey.deleteMany({ where: { userId, key } }),
        ).pipe(switchMap(() => throwError(() => err))),
      ),
    );
  }

  /**
   * Deletes keys older than RETENTION_DAYS, at most once an hour. Done on use rather than on a
   * timer because the free server sleeps (V27).
   */
  private async purgeOld(): Promise<void> {
    const now = this.clock.now().getTime();
    if (now - this.lastPurge < PURGE_EVERY_MS) return;
    this.lastPurge = now;
    await this.prisma.idempotencyKey.deleteMany({
      where: { createdAt: { lt: new Date(now - RETENTION_DAYS * 86_400_000) } },
    });
  }

  /** Reserves the key; returns the stored answer when the request already ran. */
  private async claim(
    userId: string,
    key: string,
    method: string,
    path: string,
    hash: string,
  ): Promise<{ status: number | null; body: unknown } | null> {
    try {
      await this.prisma.idempotencyKey.create({
        data: { userId, key, method, path, requestHash: hash },
      });
      return null;
    } catch (err) {
      if (
        !(err instanceof Prisma.PrismaClientKnownRequestError) ||
        err.code !== 'P2002'
      ) {
        throw err;
      }
    }

    const row = await this.prisma.idempotencyKey.findUnique({
      where: { userId_key: { userId, key } },
    });
    if (!row) return this.claim(userId, key, method, path, hash); // deleted meanwhile: try again
    if (row.requestHash !== hash) {
      throw new UnprocessableEntityException(
        'This Idempotency-Key was already used for a different change',
      );
    }
    if (row.status === IdempotencyStatus.COMPLETED) {
      return { status: row.responseStatus, body: row.responseBody };
    }
    // Still running. An attempt interrupted by a server restart is taken over once it is stale.
    const staleBefore = new Date(this.clock.now().getTime() - STALE_AFTER_MS);
    const { count } = await this.prisma.idempotencyKey.updateMany({
      where: {
        userId,
        key,
        status: IdempotencyStatus.IN_PROGRESS,
        createdAt: { lt: staleBefore },
      },
      data: { createdAt: this.clock.now() },
    });
    if (count === 1) return null;
    throw new ConflictException({
      message: 'This change is still being saved; try again in a moment',
      code: IN_PROGRESS,
    });
  }
}

/** The answer as plain JSON (Decimals become strings, exactly as the client received them). */
function toJson(result: unknown): Prisma.InputJsonValue | typeof Prisma.DbNull {
  if (result === undefined || result === null) return Prisma.DbNull;
  return JSON.parse(JSON.stringify(result)) as Prisma.InputJsonValue;
}
