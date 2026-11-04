import { SetMetadata } from '@nestjs/common';
import type { AuditableEntity } from './auditable-entities';

export const AUDIT_KEY = 'audit';
export const AUDIT_IN_SERVICE_KEY = 'auditInService';

export interface AuditOptions {
  /** Business name of the action, e.g. "user.updated". */
  action: string;
  /** If set, the interceptor loads this record before AND after the handler, for before/after values. */
  entity?: AuditableEntity;
  /** Route param holding the record id (default "id"). For creates, the id is read from the response. */
  idParam?: string;
}

/**
 * Describes how a write route is audited.
 * Example: @Audit({ action: 'user.updated', entity: 'User' }) on PATCH /users/:id
 * Without it, writes are still audited, with action "PATCH /users/:id" and after = response body.
 */
export const Audit = (options: AuditOptions) => SetMetadata(AUDIT_KEY, options);

/**
 * The handler's service writes its own, more precise audit rows (e.g. inside its DB transaction,
 * or for events like failed logins). The interceptor then skips it to avoid duplicates.
 */
export const AuditedInService = () => SetMetadata(AUDIT_IN_SERVICE_KEY, true);
