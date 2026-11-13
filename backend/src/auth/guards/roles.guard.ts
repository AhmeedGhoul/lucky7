import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Role } from '@prisma/client';
import type { AuthenticatedRequest } from '../auth.types';
import { ROLES_KEY, VIEWER_CAN_WRITE_KEY } from '../decorators/roles.decorator';

const WRITE_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);

/**
 * Global guard that runs after JwtAuthGuard.
 * - V15: a VIEWER is read-only: every write is refused (403) unless the route is marked
 *   @ViewerCanWrite() (it changes no financial data).
 * - If the route has @Roles(...), the logged-in user's role must be one of them (else 403).
 */
@Injectable()
export class RolesGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const handlers = [context.getHandler(), context.getClass()];
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const user = request.user;

    if (
      user?.role === Role.VIEWER &&
      WRITE_METHODS.has(request.method) &&
      this.reflector.getAllAndOverride<boolean>(
        VIEWER_CAN_WRITE_KEY,
        handlers,
      ) !== true
    ) {
      throw new ForbiddenException(
        'Viewers can look at everything but cannot change anything',
      );
    }

    const required = this.reflector.getAllAndOverride<Role[] | undefined>(
      ROLES_KEY,
      handlers,
    );
    if (!required || required.length === 0) return true;
    if (!user || !required.includes(user.role)) {
      throw new ForbiddenException(
        'You do not have permission to perform this action',
      );
    }
    return true;
  }
}
