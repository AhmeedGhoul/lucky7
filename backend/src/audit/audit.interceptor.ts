import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { from, Observable, switchMap } from 'rxjs';
import type { AuthenticatedRequest } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import {
  AUDIT_IN_SERVICE_KEY,
  AUDIT_KEY,
  type AuditOptions,
} from './audit.decorator';
import { AuditService } from './audit.service';
import { AUDITABLE_ENTITIES } from './auditable-entities';
import { redact } from './redact';

const WRITE_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Global interceptor: records every successful write (POST/PUT/PATCH/DELETE) in the audit log
 * with actor, action, timestamp and before/after values. Reads (GET) are not audited.
 * Failed requests are not recorded here (nothing was written); security failures such as
 * bad logins are audited by the auth service itself.
 */
@Injectable()
export class AuditInterceptor implements NestInterceptor {
  constructor(
    private readonly reflector: Reflector,
    private readonly audit: AuditService,
    private readonly prisma: PrismaService,
  ) {}

  async intercept(
    context: ExecutionContext,
    next: CallHandler,
  ): Promise<Observable<unknown>> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const handlers = [context.getHandler(), context.getClass()];
    const auditedInService = this.reflector.getAllAndOverride<boolean>(
      AUDIT_IN_SERVICE_KEY,
      handlers,
    );
    if (!WRITE_METHODS.has(request.method) || auditedInService) {
      return next.handle();
    }

    const options = this.reflector.getAllAndOverride<AuditOptions | undefined>(
      AUDIT_KEY,
      handlers,
    );
    const rawId: unknown = request.params?.[options?.idParam ?? 'id'];
    const paramId = typeof rawId === 'string' ? rawId : undefined;
    const load = options?.entity
      ? AUDITABLE_ENTITIES[options.entity]
      : undefined;
    const before =
      load && paramId ? await load(this.prisma, paramId) : undefined;

    return next
      .handle()
      .pipe(
        switchMap((result: unknown) =>
          from(
            this.writeAudit(request, options, paramId, before, result).then(
              () => result,
            ),
          ),
        ),
      );
  }

  private async writeAudit(
    request: AuthenticatedRequest,
    options: AuditOptions | undefined,
    paramId: string | undefined,
    before: unknown,
    result: unknown,
  ): Promise<void> {
    const entityId = paramId ?? idOf(result);
    const load = options?.entity
      ? AUDITABLE_ENTITIES[options.entity]
      : undefined;
    const after = load && entityId ? await load(this.prisma, entityId) : result;
    const routePath =
      (request.route as { path?: string } | undefined)?.path ?? request.path;

    await this.audit.record({
      actorUserId: request.user?.id ?? null,
      action: options?.action ?? `${request.method} ${routePath}`,
      entityType: options?.entity ?? routePath,
      entityId: entityId && UUID_RE.test(entityId) ? entityId : null,
      before: redact(before ?? undefined),
      after: redact(after ?? undefined),
      ipAddress: request.ip ?? null,
    });
  }
}

function idOf(result: unknown): string | undefined {
  if (result && typeof result === 'object' && 'id' in result) {
    const id = result.id;
    return typeof id === 'string' ? id : undefined;
  }
  return undefined;
}
