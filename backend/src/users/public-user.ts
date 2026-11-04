import { Role, User } from '@prisma/client';

/** A user as the API shows it. Never contains passwordHash. */
export interface PublicUser {
  id: string;
  email: string;
  fullName: string;
  role: Role;
  isActive: boolean;
  personId: string | null;
  createdAt: Date;
  updatedAt: Date;
}

export function toPublicUser(user: User): PublicUser {
  return {
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    role: user.role,
    isActive: user.isActive,
    personId: user.personId,
    createdAt: user.createdAt,
    updatedAt: user.updatedAt,
  };
}
