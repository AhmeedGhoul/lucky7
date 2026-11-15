import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  isStale,
  lastChangeOf,
  StaleVersionException,
} from '../common/stale-version';
import {
  AccountClassification,
  Prisma,
  Role,
  TodoPriority,
  TodoStatus,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly, todayIn } from '../common/dates';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateTodoDto,
  ListTodosQueryDto,
  UpdateTodoDto,
} from './dto/todo.dto';

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

const include = {
  responsibleUser: { select: { id: true, fullName: true } },
  createdBy: { select: { id: true, fullName: true } },
  suggestedAccount: { select: { id: true, name: true } },
  person: { select: { id: true, fullName: true } },
} satisfies Prisma.TodoItemInclude;
type Row = Prisma.TodoItemGetPayload<{ include: typeof include }>;

const PRIORITY_RANK: Record<TodoPriority, number> = {
  HIGH: 0,
  MEDIUM: 1,
  LOW: 2,
};
const STATUS_RANK: Record<TodoStatus, number> = {
  IN_PROGRESS: 0,
  TODO: 1,
  DONE: 2,
};

/** P&L classes a planned purchase or collection can hint at (not the control or cash accounts). */
const HINT_CLASSES = new Set<AccountClassification>([
  'REVENUE',
  'CONTRA_REVENUE',
  'DIRECT_COST',
  'EXPENSE',
  'OVERHEAD',
  'AFFILIATION_FEE',
  'LOSS',
]);

export function todoView(r: Row, today: string) {
  const due = r.dueDate ? formatDateOnly(r.dueDate) : null;
  const open = r.status !== TodoStatus.DONE;
  return {
    id: r.id,
    title: r.title,
    description: r.description,
    dueDate: due,
    priority: r.priority,
    status: r.status,
    responsibleUser: r.responsibleUser,
    expectedAmount: r.expectedAmount?.toFixed(3) ?? null,
    suggestedAccount: r.suggestedAccount,
    person: r.person,
    completedAt: r.completedAt,
    createdBy: r.createdBy,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
    overdue: open && due !== null && due < today,
    dueToday: open && due === today,
  };
}
export type TodoView = ReturnType<typeof todoView>;

/** Open first (in progress, then to do), soonest due first (no date last), high priority first. */
export function compareTodos(a: TodoView, b: TodoView): number {
  return (
    STATUS_RANK[a.status] - STATUS_RANK[b.status] ||
    (a.dueDate ?? '9999').localeCompare(b.dueDate ?? '9999') ||
    PRIORITY_RANK[a.priority] - PRIORITY_RANK[b.priority] ||
    b.createdAt.getTime() - a.createdAt.getTime()
  );
}

/**
 * The To-Do list (spec §12). Items are reminders: completing one never posts anything, and the
 * expected amount and account are hints for later. Every write is audited. Only VP Finance can
 * give an item to someone else.
 */
@Injectable()
export class TodosService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  private today() {
    return todayIn(this.clock.now());
  }

  async list(q: ListTodosQueryDto, user: AuthUser) {
    const rows = await this.prisma.todoItem.findMany({
      where: {
        status: q.status?.length ? { in: q.status } : undefined,
        responsibleUserId: q.mine ? user.id : undefined,
      },
      include,
      take: 500,
    });
    const today = this.today();
    const items = rows.map((r) => todoView(r, today)).sort(compareTodos);
    return { items };
  }

  async get(id: string) {
    const row = await this.prisma.todoItem.findUnique({
      where: { id },
      include,
    });
    if (!row) throw new NotFoundException('To-Do item not found');
    return todoView(row, this.today());
  }

  async create(dto: CreateTodoDto, actor: Actor) {
    const responsibleUserId = await this.responsible(
      dto.responsibleUserId,
      actor.user.id,
      actor,
    );
    await this.checkLinks(dto.suggestedAccountId, dto.personId);
    const created = await this.prisma.$transaction(async (tx) => {
      const row = await tx.todoItem.create({
        data: {
          title: dto.title.trim(),
          description: dto.description?.trim() || null,
          dueDate: dto.dueDate ? parseDateOnly(dto.dueDate) : null,
          priority: dto.priority ?? TodoPriority.MEDIUM,
          responsibleUserId,
          expectedAmount: dto.expectedAmount ?? null,
          suggestedAccountId: dto.suggestedAccountId ?? null,
          personId: dto.personId ?? null,
          createdById: actor.user.id,
        },
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'todo.created',
          entityType: 'TodoItem',
          entityId: row.id,
          after: redact(row),
        },
        tx,
      );
      return row;
    });
    return this.get(created.id);
  }

  /** [expectedVersion]: the `updatedAt` the edit was based on (V29 `If-Match`); refused if it moved on. */
  async update(
    id: string,
    dto: UpdateTodoDto,
    actor: Actor,
    expectedVersion?: Date,
  ) {
    const before = await this.prisma.todoItem.findUnique({ where: { id } });
    if (!before) throw new NotFoundException('To-Do item not found');
    if (isStale(before.updatedAt, expectedVersion)) {
      throw new StaleVersionException(
        'To-Do item',
        await lastChangeOf(this.prisma, 'TodoItem', id),
      );
    }
    const responsibleUserId =
      dto.responsibleUserId === undefined
        ? undefined
        : await this.responsible(
            dto.responsibleUserId,
            before.responsibleUserId,
            actor,
          );
    await this.checkLinks(
      dto.suggestedAccountId ?? undefined,
      dto.personId ?? undefined,
    );

    const data: Prisma.TodoItemUncheckedUpdateInput = {};
    if (dto.title !== undefined) data.title = dto.title.trim();
    if (dto.description !== undefined)
      data.description = dto.description?.trim() || null;
    if (dto.dueDate !== undefined)
      data.dueDate = dto.dueDate ? parseDateOnly(dto.dueDate) : null;
    if (dto.priority !== undefined) data.priority = dto.priority;
    if (responsibleUserId !== undefined)
      data.responsibleUserId = responsibleUserId;
    if (dto.expectedAmount !== undefined)
      data.expectedAmount = dto.expectedAmount;
    if (dto.suggestedAccountId !== undefined)
      data.suggestedAccountId = dto.suggestedAccountId;
    if (dto.personId !== undefined) data.personId = dto.personId;
    if (dto.status !== undefined && dto.status !== before.status) {
      data.status = dto.status;
      // Completing a To-Do only changes its status (spec §18): nothing posts.
      data.completedAt =
        dto.status === TodoStatus.DONE ? this.clock.now() : null;
    }
    if (Object.keys(data).length === 0)
      throw new BadRequestException('Nothing to update');

    await this.prisma.$transaction(async (tx) => {
      if (expectedVersion) {
        // V29: lose the race to an edit saved since `before` was read.
        const { count } = await tx.todoItem.updateMany({
          where: { id, updatedAt: before.updatedAt },
          data,
        });
        if (count === 0) {
          throw new StaleVersionException(
            'To-Do item',
            await lastChangeOf(this.prisma, 'TodoItem', id),
          );
        }
      }
      const after = expectedVersion
        ? await tx.todoItem.findUniqueOrThrow({ where: { id } })
        : await tx.todoItem.update({ where: { id }, data });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action:
            data.status !== undefined ? 'todo.status_changed' : 'todo.updated',
          entityType: 'TodoItem',
          entityId: id,
          before: redact(before),
          after: redact(after),
        },
        tx,
      );
    });
    return this.get(id);
  }

  /** Delete an item (it is only a reminder). VP Finance, or the person who wrote it. */
  async remove(id: string, actor: Actor) {
    const before = await this.prisma.todoItem.findUnique({ where: { id } });
    if (!before) throw new NotFoundException('To-Do item not found');
    if (
      actor.user.role !== Role.VP_FINANCE &&
      before.createdById !== actor.user.id
    )
      throw new ForbiddenException(
        'Only VP Finance or the person who wrote it can delete a To-Do item',
      );
    await this.prisma.$transaction(async (tx) => {
      await tx.todoItem.delete({ where: { id } });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'todo.deleted',
          entityType: 'TodoItem',
          entityId: id,
          before: redact(before),
        },
        tx,
      );
    });
  }

  /** Open items for the dashboard and notifications. */
  async open(userId?: string) {
    const rows = await this.prisma.todoItem.findMany({
      where: {
        status: { not: TodoStatus.DONE },
        responsibleUserId: userId,
      },
      include,
    });
    const today = this.today();
    return rows.map((r) => todoView(r, today)).sort(compareTodos);
  }

  private async responsible(
    requested: string | undefined,
    current: string,
    actor: Actor,
  ): Promise<string> {
    if (requested === undefined || requested === current) return current;
    if (actor.user.role !== Role.VP_FINANCE)
      throw new ForbiddenException(
        'Only VP Finance can give a To-Do item to someone else',
      );
    const target = await this.prisma.user.findUnique({
      where: { id: requested },
    });
    if (!target || !target.isActive)
      throw new BadRequestException('responsibleUserId must be an active user');
    if (target.role === Role.VIEWER)
      throw new BadRequestException(
        'A viewer cannot be responsible for a To-Do item',
      );
    return requested;
  }

  private async checkLinks(accountId?: string, personId?: string) {
    if (accountId) {
      const acc = await this.prisma.chartOfAccount.findUnique({
        where: { id: accountId },
      });
      if (!acc || !acc.isActive || !acc.isPostable)
        throw new BadRequestException(
          'suggestedAccountId must be an active account',
        );
      if (!HINT_CLASSES.has(acc.classification))
        throw new BadRequestException(
          'suggestedAccountId must be an income or expense account',
        );
    }
    if (personId) {
      const p = await this.prisma.person.findUnique({
        where: { id: personId },
      });
      if (!p || !p.isActive)
        throw new BadRequestException('personId must be an active person');
    }
  }
}
