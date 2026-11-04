import { Role } from '@prisma/client';
import type { Request } from 'express';

/** What we put inside the access token. Keep it small: no personal data. */
export interface AccessTokenPayload {
  sub: string; // user id
  role: Role;
}

/** The logged-in user, attached to the request by JwtAuthGuard (re-read from the DB on every request). */
export interface AuthUser {
  id: string;
  email: string;
  fullName: string;
  role: Role;
}

export interface AuthenticatedRequest extends Request {
  user?: AuthUser;
}
