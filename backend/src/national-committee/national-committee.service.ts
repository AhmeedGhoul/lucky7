import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  ExchangeDirection,
  JournalSourceType,
  NcComponent,
  Prisma,
} from '@prisma/client';
import type { ApprovalActor } from '../approvals/approvals.service';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import { Clock } from '../common/clock';
import {
  addDays,
  formatDateOnly,
  parseDateOnly,
  todayIn,
} from '../common/dates';
import { inMonth } from '../exchange/list-filters';
import { LedgerService } from '../ledger/ledger.service';
import type { LineInput } from '../ledger/ledger.validation';
import { PrismaService } from '../prisma/prisma.service';
import { loadPostingAccounts } from '../transactions/posting';
import { TreasuryGuard } from '../treasury/treasury-guard';
import { CreateNcPaymentDto, isMonth, UpdateNcPayableDto } from './dto/nc.dto';
import { allocatePayment } from './nc-allocation';
import {
  addMonths,
  CalculatedLine,
  calculateMonth,
  Calculation,
  compareLines,
  defaultDueDate,
  firstDayOf,
  isOverdue,
  NC_ACCOUNT_BY_COMPONENT,
  ncStatus,
} from './nc-rates';

const ZERO = new Prisma.Decimal(0);
const LOCATION_NAME: Record<string, string> = {
  BANK_1: 'Bank Account 1',
  BANK_2: 'Bank Account 2',
  PETTY_CASH: 'Petty Cash',
};

const payableInclude = {
  lines: true,
  payments: {
    orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
    include: {
      createdBy: { select: { id: true, fullName: true } },
      reversedBy: { select: { id: true, fullName: true } },
    },
  },
  calculatedBy: { select: { id: true, fullName: true } },
} satisfies Prisma.NcPayableInclude;
type PayableRow = Prisma.NcPayableGetPayload<{
  include: typeof payableInclude;
}>;

function lineView(l: CalculatedLine) {
  return {
    component: l.component,
    duration: l.duration,
    count: l.count,
    rate: l.rate.toFixed(3),
    amount: l.amount.toFixed(3),
  };
}

/**
 * National Committee payments (spec §8). A month's payable is calculated from the synced exchange
 * participants (APDs approved in the month, realizations realized in the month, Tunis time) plus
 * the fixed component. The payable never posts. A payment posts one balanced entry
 * (Dr Fixed Payment / Royalty accounts, Cr Bank 1 / Bank 2 / Petty Cash, A1), never more than what
 * is still owed. A correction is a reversal with a reason.
 */
@Injectable()
export class NationalCommitteeService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly guard: TreasuryGuard,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  private today() {
    return todayIn(this.clock.now());
  }

  /** The current month; later months can't be calculated or paid yet. */
  currentMonth() {
    return this.today().slice(0, 7);
  }

  private assertMonth(month: string) {
    if (!isMonth(month))
      throw new BadRequestException('month must look like 2026-11');
    if (month > this.currentMonth())
      throw new BadRequestException(
        'A month in the future cannot be calculated or paid yet',
      );
  }

  /** The month's participants as GIS has them now (OGX by approval date, ICX by realization date). */
  private async participantsIn(
    from: string,
    to: string, // months, inclusive
    db: Prisma.TransactionClient = this.prisma,
  ) {
    // One day of margin each side: inMonth() then decides in Tunis time.
    const gte = parseDateOnly(addDays(firstDayOf(from), -1));
    const lt = parseDateOnly(addDays(firstDayOf(addMonths(to, 1)), 1));
    return db.exchangeParticipant.findMany({
      where: {
        OR: [
          { direction: ExchangeDirection.OGX, dateApproved: { gte, lt } },
          { direction: ExchangeDirection.ICX, dateRealized: { gte, lt } },
        ],
        // V22: a re-approved participant is never counted (the NC does not charge it again).
        NOT: { collection: { is: { reapprovedAt: { not: null } } } },
      },
      select: {
        direction: true,
        category: true,
        duration: true,
        dateApproved: true,
        dateRealized: true,
        fullName: true,
      },
    });
  }

  private async liveCalculation(
    month: string,
    db: Prisma.TransactionClient = this.prisma,
  ): Promise<Calculation> {
    const rows = await this.participantsIn(month, month, db);
    return calculateMonth(
      rows.filter((r) => inMonth(r, month)),
      firstDayOf(month),
    );
  }

  /** The table in Operations: one row per month of the year (up to this month). */
  async year(year?: number) {
    const current = this.currentMonth();
    const y = year ?? Number(current.slice(0, 4));
    const months: string[] = [];
    for (let m = 1; m <= 12; m++) {
      const month = `${y}-${String(m).padStart(2, '0')}`;
      if (month <= current) months.push(month);
    }
    if (months.length === 0) return { year: y, months: [], totals: totals([]) };

    const [payables, participants] = await Promise.all([
      this.prisma.ncPayable.findMany({
        where: {
          month: {
            gte: parseDateOnly(firstDayOf(months[0])),
            lte: parseDateOnly(firstDayOf(months[months.length - 1])),
          },
        },
        include: payableInclude,
      }),
      this.participantsIn(months[0], months[months.length - 1]),
    ]);
    const byMonth = new Map(
      payables.map((p) => [formatDateOnly(p.month).slice(0, 7), p]),
    );
    const today = this.today();
    const rows = months
      .map((month) => {
        const stored = byMonth.get(month);
        const live = calculateMonth(
          participants.filter((p) => inMonth(p, month)),
          firstDayOf(month),
        );
        return this.summary(month, stored ?? null, live, today);
      })
      .reverse(); // newest first
    return { year: y, months: rows, totals: totals(rows) };
  }

  private summary(
    month: string,
    stored: PayableRow | null,
    live: Calculation,
    today: string,
  ) {
    const active = stored?.payments.filter((p) => !p.reversedAt) ?? [];
    const paid = active.reduce((s, p) => s.plus(p.amount), ZERO);
    const total = stored?.total ?? live.total;
    const status = ncStatus(stored !== null, total, paid);
    const dueDate = stored
      ? formatDateOnly(stored.dueDate)
      : defaultDueDate(month);
    return {
      month,
      calculated: stored !== null,
      total: total.toFixed(3),
      paid: paid.toFixed(3),
      outstanding: Prisma.Decimal.max(total.minus(paid), ZERO).toFixed(3),
      status,
      dueDate,
      // Only a calculated month can be late: older months may have been paid before the app.
      overdue: stored !== null && isOverdue(status, dueDate, today),
      /** GIS counts changed since the month was calculated: recalculate to update. */
      changedSinceCalculation:
        stored !== null && !stored.total.equals(live.total),
      paymentDates: active.map((p) => formatDateOnly(p.date)),
      liveTotal: live.total.toFixed(3),
      unpriced: live.unpriced,
    };
  }

  /** One month: counts × rates (stored, and as GIS has them now) and every payment. */
  async get(month: string) {
    if (!isMonth(month))
      throw new BadRequestException('month must look like 2026-11');
    const [stored, live] = await Promise.all([
      this.findPayable(month),
      this.liveCalculation(month),
    ]);
    const summary = this.summary(month, stored, live, this.today());
    return {
      ...summary,
      id: stored?.id ?? null,
      calculatedAt: stored?.calculatedAt ?? null,
      calculatedBy: stored?.calculatedBy ?? null,
      lines: stored
        ? [...stored.lines].sort(compareLines).map((l) => ({
            component: l.component,
            duration: l.duration,
            count: l.count,
            rate: l.rate.toFixed(3),
            amount: l.amount.toFixed(3),
          }))
        : live.lines.map(lineView),
      liveLines: live.lines.map(lineView),
      payments: (stored?.payments ?? []).map((p) => ({
        id: p.id,
        amount: p.amount.toFixed(3),
        date: formatDateOnly(p.date),
        location: p.location,
        description: p.description,
        createdBy: p.createdBy,
        createdAt: p.createdAt,
        reversedAt: p.reversedAt,
        reversedBy: p.reversedBy,
        reversalReason: p.reversalReason,
      })),
    };
  }

  private findPayable(
    month: string,
    db: Prisma.TransactionClient = this.prisma,
  ) {
    return db.ncPayable.findUnique({
      where: { month: parseDateOnly(firstDayOf(month)) },
      include: payableInclude,
    });
  }

  /**
   * Calculate (or recalculate) a month from the synced data. Never posts. One payable per month:
   * the fixed component is generated once. A recalculation cannot go below what was already paid.
   */
  async calculate(month: string, actor: ApprovalActor) {
    this.assertMonth(month);
    await this.prisma.$transaction(async (tx) => {
      await this.calculateIn(tx, month, actor);
    });
    return this.get(month);
  }

  private async calculateIn(
    tx: Prisma.TransactionClient,
    month: string,
    actor: ApprovalActor,
  ) {
    const calc = await this.liveCalculation(month, tx);
    const accountIds = await this.componentAccounts(tx);
    const lines = calc.lines.map((l) => ({
      component: l.component,
      duration: l.duration,
      count: l.count,
      rate: l.rate,
      amount: l.amount,
      accountId: accountIds[l.component],
    }));
    const existing = await this.lockedPayable(tx, month);
    const now = this.clock.now();

    if (!existing) {
      const created = await tx.ncPayable.create({
        data: {
          month: parseDateOnly(firstDayOf(month)),
          dueDate: parseDateOnly(defaultDueDate(month)),
          total: calc.total,
          calculatedAt: now,
          calculatedById: actor.user.id,
          lines: { create: lines },
        },
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'nc_payable.calculated',
          entityType: 'NcPayable',
          entityId: created.id,
          after: redact({ month, total: calc.total, lines }),
        },
        tx,
      );
      return created.id;
    }

    const paid = await this.paidOn(tx, existing.id);
    if (calc.total.lessThan(paid))
      throw new ConflictException(
        `The new amount (${calc.total.toFixed(3)} TND) would be below what was already paid (${paid.toFixed(3)} TND)`,
      );
    await tx.ncPayableLine.deleteMany({ where: { payableId: existing.id } });
    await tx.ncPayable.update({
      where: { id: existing.id },
      data: {
        total: calc.total,
        calculatedAt: now,
        calculatedById: actor.user.id,
        lines: { create: lines },
      },
    });
    await this.audit.record(
      {
        actorUserId: actor.user.id,
        ipAddress: actor.ip,
        action: 'nc_payable.recalculated',
        entityType: 'NcPayable',
        entityId: existing.id,
        before: redact({ total: existing.total }),
        after: redact({ total: calc.total, lines }),
      },
      tx,
    );
    return existing.id;
  }

  /** Move the "pay by" date (e.g. "we pay it next month"). Calculates the month first if needed. */
  async setDueDate(
    month: string,
    dto: UpdateNcPayableDto,
    actor: ApprovalActor,
  ) {
    this.assertMonth(month);
    if (dto.dueDate < firstDayOf(month))
      throw new BadRequestException(
        'The pay-by date cannot be before the month starts',
      );
    await this.prisma.$transaction(async (tx) => {
      const id =
        (await this.lockedPayable(tx, month))?.id ??
        (await this.calculateIn(tx, month, actor));
      const before = await tx.ncPayable.findUniqueOrThrow({ where: { id } });
      await tx.ncPayable.update({
        where: { id },
        data: { dueDate: parseDateOnly(dto.dueDate) },
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'nc_payable.due_date_changed',
          entityType: 'NcPayable',
          entityId: id,
          before: { dueDate: formatDateOnly(before.dueDate) },
          after: { dueDate: dto.dueDate },
        },
        tx,
      );
    });
    return this.get(month);
  }

  /**
   * Record a real payment (spec §8.4 step 14). Calculates the month first if nobody did. Posts once:
   * Dr the month's accounts (fixed first, then products) / Cr the chosen location.
   */
  async pay(month: string, dto: CreateNcPaymentDto, actor: ApprovalActor) {
    this.assertMonth(month);
    await this.prisma.$transaction(async (tx) => {
      const id =
        (await this.lockedPayable(tx, month))?.id ??
        (await this.calculateIn(tx, month, actor));
      const payable = await tx.ncPayable.findUniqueOrThrow({
        where: { id },
        include: { lines: true },
      });
      const amount = new Prisma.Decimal(dto.amount);
      const paid = await this.paidOn(tx, id);
      const outstanding = payable.total.minus(paid);
      if (amount.greaterThan(outstanding))
        throw new BadRequestException(
          `This payment would exceed what is owed for ${month} (outstanding ${Prisma.Decimal.max(outstanding, ZERO).toFixed(3)} TND)`,
        );

      const payment = await tx.ncPayment.create({
        data: {
          payableId: id,
          amount,
          date: parseDateOnly(dto.date ?? this.today()),
          location: dto.location,
          description: dto.description ?? null,
          createdById: actor.user.id,
        },
      });
      const cash = (await loadPostingAccounts(tx))[dto.location];
      const parts = allocatePayment(
        amount,
        await this.accountsDue(tx, payable),
      );
      const lines: LineInput[] = [
        ...parts.map((p) => ({
          accountId: p.accountId,
          debit: p.amount.toFixed(3),
        })),
        { accountId: cash, credit: amount.toFixed(3) },
      ];
      await this.guard.assertNoOverdraw(tx, lines);
      await this.ledger.postEntry(
        {
          entryDate: payment.date,
          description: `DM payment for ${month}`,
          sourceType: JournalSourceType.NC_PAYMENT,
          sourceId: payment.id,
          createdById: actor.user.id,
          lines,
        },
        tx,
      );
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'nc_payment.created',
          entityType: 'NcPayment',
          entityId: payment.id,
          after: redact({ ...payment, month }),
        },
        tx,
      );
    });
    return this.get(month);
  }

  async reverse(paymentId: string, reason: string, actor: ApprovalActor) {
    const month = await this.prisma.$transaction(async (tx) => {
      const payment = await tx.ncPayment.findUnique({
        where: { id: paymentId },
        include: { payable: true },
      });
      if (!payment) throw new NotFoundException('DM payment not found');
      const { count } = await tx.ncPayment.updateMany({
        where: { id: paymentId, reversedAt: null },
        data: {
          reversedAt: this.clock.now(),
          reversedById: actor.user.id,
          reversalReason: reason,
        },
      });
      if (count === 0)
        throw new ConflictException('This payment was already reversed');
      const entry = await tx.journalEntry.findFirstOrThrow({
        where: {
          sourceType: JournalSourceType.NC_PAYMENT,
          sourceId: paymentId,
          reversesEntryId: null,
        },
      });
      await this.ledger.reverseEntry(entry.id, reason, actor.user.id, tx);
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'nc_payment.reversed',
          entityType: 'NcPayment',
          entityId: paymentId,
          before: redact(payment),
          after: redact({ reversedAt: this.clock.now(), reason }),
        },
        tx,
      );
      return formatDateOnly(payment.payable.month).slice(0, 7);
    });
    return this.get(month);
  }

  /** For the approval summary and the participant-style "waiting" banner. */
  async paymentInfo(paymentId: string) {
    const p = await this.prisma.ncPayment.findUnique({
      where: { id: paymentId },
      include: { payable: true },
    });
    if (!p) throw new NotFoundException('DM payment not found');
    return {
      amount: p.amount,
      month: formatDateOnly(p.payable.month).slice(0, 7),
    };
  }

  /** Dashboard and notifications: unpaid months up to now, oldest first. */
  async openMonths() {
    const today = this.today();
    const current = this.currentMonth();
    const [payables, live] = await Promise.all([
      this.prisma.ncPayable.findMany({
        include: payableInclude,
        orderBy: { month: 'asc' },
      }),
      this.liveCalculation(current),
    ]);
    // Only the current month needs the live counts; stored months are as calculated.
    const rows = payables.map((p) => {
      const month = formatDateOnly(p.month).slice(0, 7);
      const asStored = { lines: [], total: p.total, unpriced: 0 };
      return this.summary(month, p, month === current ? live : asStored, today);
    });
    // Last month (pay it this month) and this month, even if nobody calculated them yet.
    const previous = addMonths(current, -1);
    if (!rows.some((r) => r.month === previous))
      rows.push(
        this.summary(
          previous,
          null,
          await this.liveCalculation(previous),
          today,
        ),
      );
    if (!rows.some((r) => r.month === current))
      rows.push(this.summary(current, null, live, today));
    return rows
      .filter((r) => r.status !== 'PAID')
      .sort((a, b) => a.month.localeCompare(b.month));
  }

  static locationName(location: string) {
    return LOCATION_NAME[location] ?? location;
  }

  // ── helpers ──

  private async lockedPayable(tx: Prisma.TransactionClient, month: string) {
    const found = await tx.ncPayable.findUnique({
      where: { month: parseDateOnly(firstDayOf(month)) },
    });
    if (!found) return null;
    await tx.$queryRaw`SELECT id FROM nc_payables WHERE id = ${found.id}::uuid FOR UPDATE`;
    return tx.ncPayable.findUniqueOrThrow({ where: { id: found.id } });
  }

  private async paidOn(tx: Prisma.TransactionClient, payableId: string) {
    const agg = await tx.ncPayment.aggregate({
      where: { payableId, reversedAt: null },
      _sum: { amount: true },
    });
    return agg._sum.amount ?? ZERO;
  }

  private async componentAccounts(
    tx: Prisma.TransactionClient,
  ): Promise<Record<NcComponent, string>> {
    const names = Object.values(NC_ACCOUNT_BY_COMPONENT);
    const rows = await tx.chartOfAccount.findMany({
      where: { name: { in: names } },
      select: { id: true, name: true },
    });
    const byName = new Map(rows.map((r) => [r.name, r.id]));
    const out = {} as Record<NcComponent, string>;
    for (const [component, name] of Object.entries(NC_ACCOUNT_BY_COMPONENT)) {
      const id = byName.get(name);
      if (!id)
        throw new ConflictException(
          `The Chart of Accounts is missing "${name}"`,
        );
      out[component as NcComponent] = id;
    }
    return out;
  }

  /** Per account, in line order: what the month owes and what non-reversed payments posted to it. */
  private async accountsDue(
    tx: Prisma.TransactionClient,
    payable: {
      id: string;
      lines: {
        component: NcComponent;
        duration: PayableRow['lines'][number]['duration'];
        accountId: string;
        amount: Prisma.Decimal;
      }[];
    },
  ) {
    const order: string[] = [];
    const due = new Map<string, Prisma.Decimal>();
    for (const l of [...payable.lines].sort(compareLines)) {
      if (!due.has(l.accountId)) order.push(l.accountId);
      due.set(l.accountId, (due.get(l.accountId) ?? ZERO).plus(l.amount));
    }
    const active = await tx.ncPayment.findMany({
      where: { payableId: payable.id, reversedAt: null },
      select: { id: true },
    });
    const posted = active.length
      ? await tx.journalLine.groupBy({
          by: ['accountId'],
          where: {
            accountId: { in: order },
            entry: {
              sourceType: JournalSourceType.NC_PAYMENT,
              sourceId: { in: active.map((p) => p.id) },
              reversesEntryId: null,
            },
          },
          _sum: { debit: true },
        })
      : [];
    const paid = new Map(
      posted.map((g) => [g.accountId, g._sum.debit ?? ZERO]),
    );
    return order.map((accountId) => ({
      accountId,
      due: due.get(accountId)!,
      paid: paid.get(accountId) ?? ZERO,
    }));
  }
}

function totals(rows: { total: string; paid: string; outstanding: string }[]) {
  const sum = (k: 'total' | 'paid' | 'outstanding') =>
    rows.reduce((s, r) => s.plus(r[k]), new Prisma.Decimal(0)).toFixed(3);
  return {
    total: sum('total'),
    paid: sum('paid'),
    outstanding: sum('outstanding'),
  };
}
