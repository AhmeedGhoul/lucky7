import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  JournalSourceType,
  Prisma,
  ReconciliationStatus as Status,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly, todayIn } from '../common/dates';
import { LedgerService } from '../ledger/ledger.service';
import { CursorKey, decodeCursor, toPage } from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateReconciliationDto,
  ListReconciliationsQueryDto,
} from './dto/treasury.dto';
import { LOCATION_LABELS } from './locations';
import { buildShortageLines } from './movement-posting';
import { loadMovementAccounts, locationOf } from './treasury-accounts';
import { TreasuryGuard } from './treasury-guard';
import type { Actor } from './treasury.service';

const ENTITY = 'Reconciliation';

const reconciliationInclude = {
  cashAccount: { select: { systemKey: true } },
  reviewer: { select: { id: true, fullName: true } },
  createdBy: { select: { id: true, fullName: true } },
} satisfies Prisma.ReconciliationInclude;
type ReconciliationRow = Prisma.ReconciliationGetPayload<{
  include: typeof reconciliationInclude;
}>;

/** Rows strictly after the cursor in (date desc, createdAt desc, id desc) order. */
function olderThan(key: CursorKey): Prisma.ReconciliationWhereInput {
  const date = parseDateOnly(key.date);
  const createdAt = new Date(key.createdAt);
  return {
    OR: [
      { date: { lt: date } },
      { date, createdAt: { lt: createdAt } },
      { date, createdAt, id: { lt: key.id } },
    ],
  };
}

function toView(r: ReconciliationRow) {
  return {
    id: r.id,
    location: locationOf(r.cashAccount),
    date: formatDateOnly(r.date),
    expectedBalance: r.expectedBalance.toFixed(3),
    countedBalance: r.countedBalance.toFixed(3),
    difference: r.difference.toFixed(3),
    explanation: r.explanation,
    status: r.status,
    resolution: r.resolution,
    reviewer: r.reviewer,
    resolvedAt: r.resolvedAt,
    createdBy: r.createdBy,
    createdAt: r.createdAt,
  };
}

/**
 * Reconciliation and cash shortage (spec §6.3):
 * - compare the book balance with a bank statement or a physical petty-cash count;
 * - a difference stays UNDER_INVESTIGATION (nothing posted) until a VP decides;
 * - a confirmed shortage posts Dr Cash Shortage / Theft, Cr the location — a P&L loss;
 * - or the VP resolves it without a loss (e.g. a missing transaction was then recorded).
 */
@Injectable()
export class ReconciliationService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly guard: TreasuryGuard,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  async create(dto: CreateReconciliationDto, actor: Actor) {
    const account = await this.prisma.chartOfAccount.findUniqueOrThrow({
      where: { systemKey: dto.location },
    });
    const date = dto.date ?? todayIn(this.clock.now());
    const counted = new Prisma.Decimal(dto.countedBalance);

    return this.prisma.$transaction(async (tx) => {
      // Lock the location (same key as the overdraw guard) so no movement can commit while we read,
      // then read the book balance as of the count date inside this transaction.
      await this.guard.lock(tx, account.id);
      const expected = await this.ledger.balanceIn(tx, account, {
        to: parseDateOnly(date),
      });
      const difference = counted.minus(expected);
      const matched = difference.isZero();

      const row = await tx.reconciliation.create({
        data: {
          cashAccountId: account.id,
          date: parseDateOnly(date),
          expectedBalance: expected,
          countedBalance: counted,
          difference,
          explanation: dto.explanation ?? null,
          status: matched
            ? Status.RESOLVED_NO_LOSS
            : Status.UNDER_INVESTIGATION,
          resolution: matched ? 'Counted balance matches the book' : null,
          resolvedAt: matched ? new Date() : null,
          createdById: actor.user.id,
        },
        include: reconciliationInclude,
      });
      const view = toView(row);
      await this.audit.record(
        {
          ...this.auditBase(actor, row.id),
          action: 'reconciliation.created',
          after: redact(view),
        },
        tx,
      );
      return view;
    });
  }

  /** VP only (controller). Books the missing money as a Cash Shortage / Theft loss. */
  async confirmShortage(id: string, resolution: string, actor: Actor) {
    const existing = await this.findRow(id);
    if (existing.status !== Status.UNDER_INVESTIGATION) {
      throw new ConflictException(
        `This reconciliation is already ${existing.status}`,
      );
    }
    if (!existing.difference.isNegative()) {
      throw new BadRequestException(
        'Only a shortage (counted below book) can be confirmed as a loss',
      );
    }
    const location = locationOf(existing.cashAccount);
    if (!location)
      throw new Error('Reconciliation is not linked to a cash location');

    return this.prisma.$transaction(async (tx) => {
      const { count } = await tx.reconciliation.updateMany({
        where: { id, status: Status.UNDER_INVESTIGATION },
        data: {
          status: Status.CONFIRMED_SHORTAGE,
          resolution,
          reviewerId: actor.user.id,
          resolvedAt: new Date(),
        },
      });
      if (count === 0)
        throw new ConflictException('This reconciliation was already decided');

      const lines = buildShortageLines(
        location,
        existing.difference.abs(),
        await loadMovementAccounts(tx),
      );
      await this.guard.assertNoOverdraw(tx, lines);
      await this.ledger.postEntry(
        {
          entryDate: existing.date,
          description: `Cash shortage confirmed: ${LOCATION_LABELS[location]}`,
          sourceType: JournalSourceType.RECONCILIATION,
          sourceId: id,
          createdById: actor.user.id,
          lines,
        },
        tx,
      );
      return this.decided(
        tx,
        existing,
        actor,
        'reconciliation.shortage_confirmed',
      );
    });
  }

  /** VP only (controller). The difference was explained: no loss, nothing posted. */
  async resolve(id: string, resolution: string, actor: Actor) {
    const existing = await this.findRow(id);
    if (existing.status !== Status.UNDER_INVESTIGATION) {
      throw new ConflictException(
        `This reconciliation is already ${existing.status}`,
      );
    }
    return this.prisma.$transaction(async (tx) => {
      const { count } = await tx.reconciliation.updateMany({
        where: { id, status: Status.UNDER_INVESTIGATION },
        data: {
          status: Status.RESOLVED_NO_LOSS,
          resolution,
          reviewerId: actor.user.id,
          resolvedAt: new Date(),
        },
      });
      if (count === 0)
        throw new ConflictException('This reconciliation was already decided');
      return this.decided(tx, existing, actor, 'reconciliation.resolved');
    });
  }

  /** Newest first, cursor-paginated. */
  async list(query: ListReconciliationsQueryDto) {
    const filter: Prisma.ReconciliationWhereInput = {
      status: query.status,
      cashAccount: query.location ? { systemKey: query.location } : undefined,
    };
    const rows = await this.prisma.reconciliation.findMany({
      where: query.cursor
        ? { AND: [filter, olderThan(decodeCursor(query.cursor))] }
        : filter,
      include: reconciliationInclude,
      orderBy: [{ date: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
    });
    return toPage(
      rows,
      query.limit,
      (r) => ({
        date: formatDateOnly(r.date),
        createdAt: r.createdAt.toISOString(),
        id: r.id,
      }),
      toView,
    );
  }

  async get(id: string) {
    return toView(await this.findRow(id));
  }

  private async decided(
    tx: Prisma.TransactionClient,
    before: ReconciliationRow,
    actor: Actor,
    action: string,
  ) {
    const row = await tx.reconciliation.findUniqueOrThrow({
      where: { id: before.id },
      include: reconciliationInclude,
    });
    const view = toView(row);
    await this.audit.record(
      {
        ...this.auditBase(actor, row.id),
        action,
        before: redact(toView(before)),
        after: redact(view),
      },
      tx,
    );
    return view;
  }

  private async findRow(id: string): Promise<ReconciliationRow> {
    const row = await this.prisma.reconciliation.findUnique({
      where: { id },
      include: reconciliationInclude,
    });
    if (!row) throw new NotFoundException('Reconciliation not found');
    return row;
  }

  private auditBase(actor: Actor, entityId: string) {
    return {
      actorUserId: actor.user.id,
      entityType: ENTITY,
      entityId,
      ipAddress: actor.ip,
    };
  }
}
