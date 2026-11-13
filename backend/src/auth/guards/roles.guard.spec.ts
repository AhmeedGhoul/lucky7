import { ExecutionContext, ForbiddenException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Role } from '@prisma/client';
import type { AuthUser } from '../auth.types';
import { VIEWER_CAN_WRITE_KEY } from '../decorators/roles.decorator';
import { RolesGuard } from './roles.guard';

function contextFor(
  user: AuthUser | undefined,
  method = 'GET',
): ExecutionContext {
  return {
    getHandler: () => undefined,
    getClass: () => undefined,
    switchToHttp: () => ({ getRequest: () => ({ user, method }) }),
  } as unknown as ExecutionContext;
}

const user = (role: Role): AuthUser => ({
  id: 'u1',
  email: 'u@example.org',
  fullName: 'U',
  role,
});

describe('RolesGuard', () => {
  const reflector = new Reflector();
  const guard = new RolesGuard(reflector);
  const requireRoles = (roles: Role[] | undefined, viewerCanWrite = false) =>
    jest
      .spyOn(reflector, 'getAllAndOverride')
      .mockImplementation((key: unknown) =>
        key === VIEWER_CAN_WRITE_KEY ? viewerCanWrite : roles,
      );

  afterEach(() => jest.restoreAllMocks());

  it('allows VP_FINANCE on a VP-only route', () => {
    requireRoles([Role.VP_FINANCE]);
    expect(guard.canActivate(contextFor(user(Role.VP_FINANCE)))).toBe(true);
  });

  it('forbids FINANCE_MANAGER on a VP-only route', () => {
    requireRoles([Role.VP_FINANCE]);
    expect(() =>
      guard.canActivate(contextFor(user(Role.FINANCE_MANAGER))),
    ).toThrow(ForbiddenException);
  });

  it('allows any logged-in user when the route has no @Roles()', () => {
    requireRoles(undefined);
    expect(guard.canActivate(contextFor(user(Role.FINANCE_MANAGER)))).toBe(
      true,
    );
  });

  it('forbids when no user is attached', () => {
    requireRoles([Role.FINANCE_MANAGER]);
    expect(() => guard.canActivate(contextFor(undefined))).toThrow(
      ForbiddenException,
    );
  });

  describe('V15: VIEWER is read-only', () => {
    it('may read any route without @Roles()', () => {
      requireRoles(undefined);
      expect(guard.canActivate(contextFor(user(Role.VIEWER), 'GET'))).toBe(
        true,
      );
    });

    it.each(['POST', 'PUT', 'PATCH', 'DELETE'])('is refused %s', (method) => {
      requireRoles(undefined);
      expect(() =>
        guard.canActivate(contextFor(user(Role.VIEWER), method)),
      ).toThrow(ForbiddenException);
    });

    it('may call a write route marked @ViewerCanWrite() (sign out, month load)', () => {
      requireRoles(undefined, true);
      expect(guard.canActivate(contextFor(user(Role.VIEWER), 'POST'))).toBe(
        true,
      );
    });

    it('other roles are not affected by the viewer rule', () => {
      requireRoles(undefined);
      expect(
        guard.canActivate(contextFor(user(Role.FINANCE_MANAGER), 'POST')),
      ).toBe(true);
    });
  });
});
