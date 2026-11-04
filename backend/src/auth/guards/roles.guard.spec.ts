import { ExecutionContext, ForbiddenException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Role } from '@prisma/client';
import type { AuthUser } from '../auth.types';
import { RolesGuard } from './roles.guard';

function contextFor(user: AuthUser | undefined): ExecutionContext {
  return {
    getHandler: () => undefined,
    getClass: () => undefined,
    switchToHttp: () => ({ getRequest: () => ({ user }) }),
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
  const requireRoles = (roles: Role[] | undefined) =>
    jest.spyOn(reflector, 'getAllAndOverride').mockReturnValue(roles);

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
});
