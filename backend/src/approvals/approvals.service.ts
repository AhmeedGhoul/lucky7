import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  ApprovalKind,
  ApprovalRequest,
  ApprovalStatus,
  Prisma,
  Role,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { isUniqueViolation } from '../common/prisma-errors';
import { PrismaService } from '../prisma/prisma.service';

/**
 * Who acts. [approvedById] is set when VP Finance approved a Finance Manager's request: the action
 * then runs as the requester (it is their record), and nothing asks for approval again.
 */
export interface ApprovalActor {
  user: AuthUser;
  ip: string | null;
  approvedById?: string;
}

/** V17: a Finance Manager's money action waits for VP Finance, unless it is that approval running. */
export function needsApproval(actor: ApprovalActor): boolean {
  return actor.user.role === Role.FINANCE_MANAGER && !actor.approvedById;
}

/** Applies an approved request. Returns the id of what it created, if anything. */
export type ApprovalHandler = (
  payload: Prisma.JsonObject,
  actor: ApprovalActor,
  request: ApprovalRequest,
) => Promise<string | null | void>;

export interface NewRequest {
  kind: ApprovalKind;
  payload: Prisma.JsonObject;
  summary: string;
  amount?: string | Prisma.Decimal | null;
  targetId?: string | null;
}

const include = {
  requestedBy: { select: { id: true, fullName: true } },
  decidedBy: { select: { id: true, fullName: true } },
} satisfies Prisma.ApprovalRequestInclude;
type Row = Prisma.ApprovalRequestGetPayload<{ include: typeof include }>;

export function toApprovalView(r: Row) {
  return {
    id: r.id,
    kind: r.kind,
    status: r.status,
    summary: r.summary,
    amount: r.amount?.toFixed(3) ?? null,
    targetId: r.targetId,
    requestedBy: r.requestedBy,
    createdAt: r.createdAt,
    decidedBy: r.decidedBy,
    decidedAt: r.decidedAt,
    note: r.note,
    resultId: r.resultId,
  };
}
export type ApprovalView = ReturnType<typeof toApprovalView>;

/**
 * Approval requests (VP decision V17). Modules create requests where a Finance Manager acts, and
 * register a handler per kind that applies the request once VP Finance approves it. Approving runs
 * exactly the same service code as a direct call (same checks, one posting, its own audit row).
 */
@Injectable()
export class ApprovalsService {
  private readonly handlers = new Map<ApprovalKind, ApprovalHandler>();

  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  register(kind: ApprovalKind, handler: ApprovalHandler): void {
    this.handlers.set(kind, handler);
  }

  async request(req: NewRequest, actor: ApprovalActor): Promise<ApprovalView> {
    try {
      return await this.prisma.$transaction(async (tx) => {
        const created = await tx.approvalRequest.create({
          data: {
            kind: req.kind,
            payload: req.payload,
            summary: req.summary,
            amount: req.amount ?? null,
            targetId: req.targetId ?? null,
            requestedById: actor.user.id,
          },
          include,
        });
        await this.audit.record(
          {
            actorUserId: actor.user.id,
            ipAddress: actor.ip,
            action: 'approval.requested',
            entityType: 'ApprovalRequest',
            entityId: created.id,
            after: redact({ ...toApprovalView(created), payload: req.payload }),
          },
          tx,
        );
        return toApprovalView(created);
      });
    } catch (e) {
      if (isUniqueViolation(e, 'approval_requests_one_pending'))
        throw new ConflictException(
          'This is already waiting for VP Finance. Wait for the decision, or cancel the request first.',
        );
      throw e;
    }
  }

  /** VP Finance and viewers see every request; a Finance Manager sees their own. Newest first. */
  async list(user: AuthUser, status?: ApprovalStatus) {
    const rows = await this.prisma.approvalRequest.findMany({
      where: {
        status,
        requestedById: user.role === Role.FINANCE_MANAGER ? user.id : undefined,
      },
      include,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 200,
    });
    return { items: rows.map(toApprovalView) };
  }

  /** The waiting requests about one record (shown on its screen). */
  async pendingFor(targetId: string): Promise<ApprovalView[]> {
    const rows = await this.prisma.approvalRequest.findMany({
      where: { targetId, status: ApprovalStatus.PENDING },
      include,
      orderBy: { createdAt: 'asc' },
    });
    return rows.map(toApprovalView);
  }

  /** Waiting requests about one exchange participant (its payments, reversals, contract). */
  async pendingForParticipant(participantId: string): Promise<ApprovalView[]> {
    const rows = await this.prisma.approvalRequest.findMany({
      where: {
        status: ApprovalStatus.PENDING,
        payload: { path: ['participantId'], equals: participantId },
      },
      include,
      orderBy: { createdAt: 'asc' },
    });
    return rows.map(toApprovalView);
  }

  /** Waiting requests matching any filter (e.g. one National Committee month). */
  async pendingWhere(
    where: Prisma.ApprovalRequestWhereInput,
  ): Promise<ApprovalView[]> {
    const rows = await this.prisma.approvalRequest.findMany({
      where: { ...where, status: ApprovalStatus.PENDING },
      include,
      orderBy: { createdAt: 'asc' },
    });
    return rows.map(toApprovalView);
  }

  async countPending(): Promise<number> {
    return this.prisma.approvalRequest.count({
      where: { status: ApprovalStatus.PENDING },
    });
  }

  /**
   * VP Finance approves: the request is claimed (so it can't run twice), then applied as the
   * requester. If applying fails (e.g. the money is no longer there), it goes back to PENDING and
   * the error is returned unchanged; VP Finance can then reject it.
   */
  async approve(id: string, vp: ApprovalActor): Promise<ApprovalView> {
    const req = await this.find(id);
    const handler = this.handlers.get(req.kind);
    if (!handler) throw new Error(`No approval handler for ${req.kind}`);
    const claimed = await this.prisma.approvalRequest.updateMany({
      where: { id, status: ApprovalStatus.PENDING },
      data: {
        status: ApprovalStatus.APPROVED,
        decidedById: vp.user.id,
        decidedAt: this.clock.now(),
      },
    });
    if (claimed.count === 0)
      throw new ConflictException('This request was already decided');

    const requester = await this.prisma.user.findUniqueOrThrow({
      where: { id: req.requestedById },
      select: { id: true, email: true, fullName: true, role: true },
    });
    let resultId: string | null = null;
    try {
      resultId =
        (await handler(
          req.payload as Prisma.JsonObject,
          {
            user: requester,
            ip: vp.ip,
            approvedById: vp.user.id,
          },
          req,
        )) ?? null;
    } catch (e) {
      await this.prisma.approvalRequest.updateMany({
        where: { id, status: ApprovalStatus.APPROVED },
        data: {
          status: ApprovalStatus.PENDING,
          decidedById: null,
          decidedAt: null,
        },
      });
      throw e;
    }
    return this.prisma.$transaction(async (tx) => {
      const done = await tx.approvalRequest.update({
        where: { id },
        data: { resultId },
        include,
      });
      await this.audit.record(
        {
          actorUserId: vp.user.id,
          ipAddress: vp.ip,
          action: 'approval.approved',
          entityType: 'ApprovalRequest',
          entityId: id,
          before: { status: ApprovalStatus.PENDING },
          after: redact(toApprovalView(done)),
        },
        tx,
      );
      return toApprovalView(done);
    });
  }

  async reject(id: string, note: string, vp: ApprovalActor) {
    if (!note.trim())
      throw new BadRequestException('Say why you reject it (a short note)');
    return this.decide(id, ApprovalStatus.REJECTED, vp, note.trim());
  }

  /** The requester withdraws their own waiting request. */
  async cancel(id: string, actor: ApprovalActor) {
    const req = await this.find(id);
    if (req.requestedById !== actor.user.id)
      throw new ForbiddenException('Only the person who asked can cancel it');
    return this.decide(id, ApprovalStatus.CANCELLED, actor, null);
  }

  private async decide(
    id: string,
    status: ApprovalStatus,
    actor: ApprovalActor,
    note: string | null,
  ) {
    return this.prisma.$transaction(async (tx) => {
      const { count } = await tx.approvalRequest.updateMany({
        where: { id, status: ApprovalStatus.PENDING },
        data: {
          status,
          decidedById: actor.user.id,
          decidedAt: this.clock.now(),
          note,
        },
      });
      if (count === 0)
        throw new ConflictException('This request was already decided');
      const row = await tx.approvalRequest.findUniqueOrThrow({
        where: { id },
        include,
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action:
            status === ApprovalStatus.REJECTED
              ? 'approval.rejected'
              : 'approval.cancelled',
          entityType: 'ApprovalRequest',
          entityId: id,
          before: { status: ApprovalStatus.PENDING },
          after: redact(toApprovalView(row)),
        },
        tx,
      );
      return toApprovalView(row);
    });
  }

  private async find(id: string): Promise<ApprovalRequest> {
    const req = await this.prisma.approvalRequest.findUnique({ where: { id } });
    if (!req) throw new NotFoundException('Approval request not found');
    return req;
  }
}
