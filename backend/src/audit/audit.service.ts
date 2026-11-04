import { Injectable } from '@nestjs/common';
import { AuditSource, Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';

export interface AuditRecord {
  actorUserId: string | null;
  action: string;
  entityType: string;
  entityId: string | null;
  ipAddress?: string | null;
  before?: Prisma.InputJsonValue;
  after?: Prisma.InputJsonValue;
  source?: AuditSource;
}

/**
 * Writes the audit log. Always pass the transaction client of the write being audited,
 * so the business change and its audit row are saved together (or not at all).
 */
@Injectable()
export class AuditService {
  constructor(private readonly prisma: PrismaService) {}

  async record(
    entry: AuditRecord,
    tx: Prisma.TransactionClient = this.prisma,
  ): Promise<void> {
    await tx.auditLog.create({
      data: {
        actorUserId: entry.actorUserId,
        action: entry.action,
        entityType: entry.entityType,
        entityId: entry.entityId,
        ipAddress: entry.ipAddress ?? null,
        before: entry.before,
        after: entry.after,
        source: entry.source ?? AuditSource.APP,
      },
    });
  }
}
