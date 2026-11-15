import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  Prisma,
  Role,
  SyncConflict,
  SyncConflictResolution,
  SyncConflictStatus,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { PrismaService } from '../prisma/prisma.service';
import { ListConflictsQueryDto, ReportConflictDto } from './sync-conflicts.dto';

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

const include = {
  user: { select: { id: true, fullName: true } },
  changedBy: { select: { id: true, fullName: true } },
  resolvedBy: { select: { id: true, fullName: true } },
} satisfies Prisma.SyncConflictInclude;

type Row = Prisma.SyncConflictGetPayload<{ include: typeof include }>;

/**
 * Who may choose what (V31):
 * - VP Finance: any conflict, either way.
 * - The owner: keep the server version always; apply their own change only when the version it
 *   clashed with was theirs too (their other phone) or saved by no one known. Over another user's
 *   change, VP Finance decides.
 */
export function canResolve(
  c: Pick<SyncConflict, 'userId' | 'changedById'>,
  user: AuthUser,
  resolution: SyncConflictResolution,
): boolean {
  if (user.role === Role.VP_FINANCE) return true;
  if (c.userId !== user.id) return false;
  if (resolution === SyncConflictResolution.KEEP_SERVER) return true;
  return c.changedById === null || c.changedById === user.id;
}

export function toView(r: Row, user: AuthUser) {
  return {
    id: r.id,
    clientChangeId: r.clientChangeId,
    entityType: r.entityType,
    entityId: r.entityId,
    label: r.label,
    attempted: r.attempted,
    owner: r.user,
    changedBy: r.changedBy,
    changedAt: r.changedAt?.toISOString() ?? null,
    status: r.status,
    resolution: r.resolution,
    resolvedBy: r.resolvedBy,
    resolvedAt: r.resolvedAt?.toISOString() ?? null,
    createdAt: r.createdAt.toISOString(),
    /** What this user may choose now (the app shows only these buttons). */
    canKeepServer:
      r.status === SyncConflictStatus.OPEN &&
      canResolve(r, user, SyncConflictResolution.KEEP_SERVER),
    canApplyMine:
      r.status === SyncConflictStatus.OPEN &&
      canResolve(r, user, SyncConflictResolution.APPLY_MINE),
  };
}

/**
 * V31: offline edit conflicts. Phones report them; VP Finance sees all, others their own; a
 * decision is stored and carried out by the owner's phone (records are never changed here).
 */
@Injectable()
export class SyncConflictsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  /** Idempotent: the same change reported twice is one conflict. */
  async report(dto: ReportConflictDto, actor: Actor) {
    const key = {
      userId_clientChangeId: {
        userId: actor.user.id,
        clientChangeId: dto.clientChangeId,
      },
    };
    const existing = await this.prisma.syncConflict.findUnique({
      where: key,
      include,
    });
    if (existing) return toView(existing, actor.user);
    const changedById =
      dto.changedById &&
      (await this.prisma.user.count({ where: { id: dto.changedById } })) > 0
        ? dto.changedById
        : null;
    try {
      const row = await this.prisma.$transaction(async (tx) => {
        const created = await tx.syncConflict.create({
          data: {
            userId: actor.user.id,
            clientChangeId: dto.clientChangeId,
            entityType: dto.entityType,
            entityId: dto.entityId ?? null,
            label: dto.label,
            attempted: (dto.attempted ?? undefined) as
              Prisma.InputJsonValue | undefined,
            changedById,
            changedAt: dto.changedAt ? new Date(dto.changedAt) : null,
          },
          include,
        });
        await this.audit.record(
          {
            actorUserId: actor.user.id,
            ipAddress: actor.ip,
            action: 'sync_conflict.reported',
            entityType: 'SyncConflict',
            entityId: created.id,
            after: {
              label: created.label,
              entityType: created.entityType,
              entityId: created.entityId,
              changedById,
            },
          },
          tx,
        );
        return created;
      });
      return toView(row, actor.user);
    } catch (e) {
      // Two reports at the same moment: the other one won.
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        const row = await this.prisma.syncConflict.findUniqueOrThrow({
          where: key,
          include,
        });
        return toView(row, actor.user);
      }
      throw e;
    }
  }

  /** VP Finance: everyone's; others: their own. Newest first. */
  async list(query: ListConflictsQueryDto, user: AuthUser) {
    const status = query.status ?? SyncConflictStatus.OPEN;
    const rows = await this.prisma.syncConflict.findMany({
      where: {
        ...(status === 'ALL' ? {} : { status }),
        ...(user.role === Role.VP_FINANCE ? {} : { userId: user.id }),
      },
      orderBy: { createdAt: 'desc' },
      take: 200,
      include,
    });
    return { items: rows.map((r) => toView(r, user)) };
  }

  async get(id: string, user: AuthUser) {
    return toView(await this.visible(id, user), user);
  }

  /** Open conflicts this user sees (VP: all), for notifications. */
  countOpen(user: AuthUser) {
    return this.prisma.syncConflict.count({
      where: {
        status: SyncConflictStatus.OPEN,
        ...(user.role === Role.VP_FINANCE ? {} : { userId: user.id }),
      },
    });
  }

  async resolve(id: string, resolution: SyncConflictResolution, actor: Actor) {
    const before = await this.visible(id, actor.user);
    if (!canResolve(before, actor.user, resolution)) {
      throw new ForbiddenException(
        'This change clashed with someone else’s: VP Finance decides',
      );
    }
    const row = await this.prisma.$transaction(async (tx) => {
      // Conditional: two decisions at the same moment, only one wins.
      const { count } = await tx.syncConflict.updateMany({
        where: { id, status: SyncConflictStatus.OPEN },
        data: {
          status: SyncConflictStatus.RESOLVED,
          resolution,
          resolvedById: actor.user.id,
          resolvedAt: this.clock.now(),
        },
      });
      if (count === 0) {
        throw new ConflictException('This conflict was already decided');
      }
      const after = await tx.syncConflict.findUniqueOrThrow({
        where: { id },
        include,
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'sync_conflict.resolved',
          entityType: 'SyncConflict',
          entityId: id,
          before: { status: before.status },
          after: { status: after.status, resolution },
        },
        tx,
      );
      return after;
    });
    return toView(row, actor.user);
  }

  /** Someone else's conflict is "not found" for anyone but VP Finance. */
  private async visible(id: string, user: AuthUser): Promise<Row> {
    const row = await this.prisma.syncConflict.findUnique({
      where: { id },
      include,
    });
    if (!row || (user.role !== Role.VP_FINANCE && row.userId !== user.id)) {
      throw new NotFoundException('Conflict not found');
    }
    return row;
  }
}
