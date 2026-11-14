import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { BudgetChangeSource, Prisma } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import type { AuthUser } from '../auth/auth.types';
import { PNL_CLASSIFICATIONS } from '../chart-of-accounts/chart-of-accounts.builder';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly, todayIn } from '../common/dates';
import { PrismaService } from '../prisma/prisma.service';
import { signedAmount } from '../reports/pnl-report';
import { SemestersService } from '../semesters/semesters';
import { budgetFileKind, rowsFromPdf, rowsFromXlsx } from './budget-file';
import { BudgetFileError, parseBudgetTable } from './budget-parse';
import { buildBudgetReport, COST_CLASSES, MonthAmounts } from './budget-report';
import { EditBudgetLineDto, SaveBudgetDto } from './budget.dto';
import {
  monthsBetween,
  semesterFor,
  semesterNumberFrom,
  semesterNumberOf,
  termLabel,
  termStartYear,
} from './term';

const MONTH_NAMES = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const monthName = (ym: string) => MONTH_NAMES[Number(ym.slice(5, 7)) - 1];

const ZERO = new Prisma.Decimal(0);
const PNL = [...PNL_CLASSIFICATIONS];

interface Actor {
  user: AuthUser;
  ip: string | null;
}

/** An uploaded file after multer (memory storage). */
export interface BudgetUpload {
  buffer: Buffer;
  originalname?: string;
  size: number;
}

/**
 * Semester budget (spec §10, V25): import from Excel or PDF, edit with a history, compare with
 * the journal, and give advice. A budget NEVER posts and never changes a balance.
 */
@Injectable()
export class BudgetService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly semesters: SemestersService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  private today() {
    return todayIn(this.clock.now());
  }

  /** The P&L accounts a budget line can use. */
  private budgetable() {
    return this.prisma.chartOfAccount.findMany({
      where: { classification: { in: PNL }, isPostable: true },
      select: { id: true, name: true, classification: true },
      orderBy: { sortOrder: 'asc' },
    });
  }

  // ── Import: read a file and show what it contains (nothing saved) ──
  async preview(
    file: BudgetUpload | undefined,
    term?: number,
    semester?: 1 | 2,
  ) {
    if (!file?.buffer?.length) throw new BadRequestException('Choose a file');
    const kind = budgetFileKind(file.buffer);
    if (!kind)
      throw new BadRequestException(
        'Upload the budget as an Excel file (.xlsx) or a PDF',
      );
    const startYear = term ?? termStartYear(this.today());
    const accounts = await this.budgetable();
    try {
      const rows =
        kind === 'xlsx'
          ? await rowsFromXlsx(file.buffer)
          : await rowsFromPdf(file.buffer);
      const parsed = parseBudgetTable(rows, accounts, startYear);
      const suggested = semesterFor(parsed.months, semester);
      // Plain-words checks shown in the preview (never blocking).
      const warnings: string[] = [];
      const fileHalf = semesterNumberOf(parsed.months[0]);
      if (semester && semester !== fileHalf)
        warnings.push(
          `This file starts in ${monthName(parsed.months[0])}, which is usually Semester ${fileHalf}. Check that you chose the right semester.`,
        );
      if (parsed.unmatched.length)
        warnings.push(
          `${parsed.unmatched.length} row(s) did not match an account of the app and will not be imported.`,
        );
      const existing = await this.prisma.semester.findFirst({
        where: {
          startDate: { lte: parseDateOnly(suggested.endDate) },
          endDate: { gte: parseDateOnly(suggested.startDate) },
        },
        include: { budget: { select: { id: true } } },
      });
      const cls = new Map(accounts.map((a) => [a.id, a.classification]));
      const totals = parsed.months.map((m) => {
        const of = (keep: (c: string) => boolean) =>
          parsed.lines
            .filter((l) => keep(cls.get(l.accountId)!))
            .reduce((s, l) => s.plus(l.amounts[m]), ZERO);
        const revenue = of((c) => c === 'REVENUE').minus(
          of((c) => c === 'CONTRA_REVENUE'),
        );
        const costs = of((c) => (COST_CLASSES as string[]).includes(c));
        return {
          month: m,
          revenue: revenue.toFixed(3),
          costs: costs.toFixed(3),
          net: revenue.minus(costs).toFixed(3),
        };
      });
      return {
        fileName: file.originalname ?? null,
        kind,
        term: termLabel(startYear),
        months: parsed.months,
        lines: parsed.lines,
        unmatched: parsed.unmatched,
        ignored: parsed.ignored,
        warnings,
        totals,
        suggestedSemester: suggested,
        existingSemester: existing && {
          id: existing.id,
          label: existing.label,
          startDate: formatDateOnly(existing.startDate),
          endDate: formatDateOnly(existing.endDate),
          hasBudget: existing.budget !== null,
        },
      };
    } catch (e) {
      if (e instanceof BudgetFileError)
        throw new BadRequestException(e.message);
      throw e;
    }
  }

  // ── Save a whole budget (new, or replacing the semester's budget) ──
  async save(dto: SaveBudgetDto, actor: Actor) {
    if (!dto.semesterId === !dto.newSemester)
      throw new BadRequestException('Give either semesterId or newSemester');
    const semester = dto.semesterId
      ? await this.semesters.findOrFail(dto.semesterId)
      : await this.prisma.semester.findUniqueOrThrow({
          where: {
            id: (await this.semesters.create(dto.newSemester!, actor)).id,
          },
        });
    const months = new Set(
      monthsBetween(
        formatDateOnly(semester.startDate),
        formatDateOnly(semester.endDate),
      ),
    );
    const allowed = new Set((await this.budgetable()).map((a) => a.id));
    const wanted = new Map<string, Prisma.Decimal>(); // "account|month" → amount
    for (const l of dto.lines) {
      if (!allowed.has(l.accountId))
        throw new BadRequestException('Only P&L accounts can be budgeted');
      if (!months.has(l.month))
        throw new BadRequestException(
          `${l.month} is not a month of ${semester.label}`,
        );
      const amount = new Prisma.Decimal(l.amount);
      if (amount.isNegative())
        throw new BadRequestException('A planned amount cannot be negative');
      wanted.set(`${l.accountId}|${l.month}`, amount);
    }

    await this.prisma.$transaction(async (tx) => {
      const budget = await tx.budget.upsert({
        where: { semesterId: semester.id },
        create: {
          semesterId: semester.id,
          sourceFileName: dto.sourceFileName ?? null,
          createdById: actor.user.id,
        },
        update: { sourceFileName: dto.sourceFileName ?? null },
        include: { lines: true },
      });
      const current = new Map(
        budget.lines.map((l) => [
          `${l.accountId}|${formatDateOnly(l.month).slice(0, 7)}`,
          l,
        ]),
      );
      const changes: Prisma.BudgetChangeCreateManyInput[] = [];
      for (const key of new Set([...current.keys(), ...wanted.keys()])) {
        const [accountId, month] = key.split('|');
        const before = current.get(key)?.amount ?? null;
        const after = wanted.get(key) ?? ZERO;
        if (before !== null && before.equals(after)) continue;
        if (before === null && after.isZero()) continue;
        changes.push({
          budgetId: budget.id,
          accountId,
          month: parseDateOnly(`${month}-01`),
          oldAmount: before,
          newAmount: after,
          source: BudgetChangeSource.IMPORT,
          changedById: actor.user.id,
        });
      }
      // Only non-zero amounts are stored: a missing line means 0.
      await tx.budgetLine.deleteMany({ where: { budgetId: budget.id } });
      await tx.budgetLine.createMany({
        data: [...wanted.entries()]
          .filter(([, v]) => !v.isZero())
          .map(([key, amount]) => {
            const [accountId, month] = key.split('|');
            return {
              budgetId: budget.id,
              accountId,
              month: parseDateOnly(`${month}-01`),
              amount,
            };
          }),
      });
      if (changes.length) await tx.budgetChange.createMany({ data: changes });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: budget.lines.length ? 'budget.replaced' : 'budget.created',
          entityType: 'Budget',
          entityId: budget.id,
          after: {
            semester: semester.label,
            sourceFileName: dto.sourceFileName ?? null,
            lines: wanted.size,
            changedAmounts: changes.length,
          },
        },
        tx,
      );
    });
    return this.report(semester.id);
  }

  // ── Edit one planned amount ──
  async editLine(semesterId: string, dto: EditBudgetLineDto, actor: Actor) {
    const budget = await this.prisma.budget.findUnique({
      where: { semesterId },
      include: { semester: true },
    });
    if (!budget) throw new NotFoundException('This semester has no budget yet');
    const months = monthsBetween(
      formatDateOnly(budget.semester.startDate),
      formatDateOnly(budget.semester.endDate),
    );
    if (!months.includes(dto.month))
      throw new BadRequestException(
        `${dto.month} is not a month of ${budget.semester.label}`,
      );
    const account = await this.prisma.chartOfAccount.findUnique({
      where: { id: dto.accountId },
    });
    if (
      !account ||
      !account.isPostable ||
      !PNL_CLASSIFICATIONS.has(account.classification)
    )
      throw new BadRequestException('Only P&L accounts can be budgeted');
    const amount = new Prisma.Decimal(dto.amount);
    const month = parseDateOnly(`${dto.month}-01`);

    await this.prisma.$transaction(async (tx) => {
      const key = {
        budgetId_accountId_month: {
          budgetId: budget.id,
          accountId: dto.accountId,
          month,
        },
      };
      const before = await tx.budgetLine.findUnique({ where: key });
      const old = before?.amount ?? ZERO;
      if (old.equals(amount)) return;
      if (amount.isZero())
        await tx.budgetLine.deleteMany({
          where: { budgetId: budget.id, accountId: dto.accountId, month },
        });
      else
        await tx.budgetLine.upsert({
          where: key,
          create: {
            budgetId: budget.id,
            accountId: dto.accountId,
            month,
            amount,
          },
          update: { amount },
        });
      await tx.budgetChange.create({
        data: {
          budgetId: budget.id,
          accountId: dto.accountId,
          month,
          oldAmount: old,
          newAmount: amount,
          reason: dto.reason ?? null,
          source: BudgetChangeSource.EDIT,
          changedById: actor.user.id,
        },
      });
      await tx.budget.update({
        where: { id: budget.id },
        data: { updatedAt: this.clock.now() },
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'budget.amount_changed',
          entityType: 'Budget',
          entityId: budget.id,
          before: {
            account: account.name,
            month: dto.month,
            amount: old.toFixed(3),
          },
          after: {
            account: account.name,
            month: dto.month,
            amount: amount.toFixed(3),
            reason: dto.reason ?? null,
          },
        },
        tx,
      );
    });
    return this.report(semesterId);
  }

  // ── Reads ──
  async list() {
    const rows = await this.prisma.semester.findMany({
      include: { budget: { include: { _count: { select: { lines: true } } } } },
      orderBy: { startDate: 'desc' },
    });
    const today = this.today();
    return rows.map((s) => ({
      semesterId: s.id,
      label: s.label,
      startDate: formatDateOnly(s.startDate),
      endDate: formatDateOnly(s.endDate),
      term: termLabel(termStartYear(formatDateOnly(s.startDate))),
      current:
        formatDateOnly(s.startDate) <= today &&
        today <= formatDateOnly(s.endDate),
      semesterNumber: semesterNumberFrom(s.label, formatDateOnly(s.startDate)),
      hasBudget: s.budget !== null,
      lines: s.budget?._count.lines ?? 0,
      updatedAt: s.budget?.updatedAt ?? null,
    }));
  }

  /** The budget of the semester that contains today, if any (Home, notifications). */
  async current() {
    const d = parseDateOnly(this.today());
    const s = await this.prisma.semester.findFirst({
      where: {
        startDate: { lte: d },
        endDate: { gte: d },
        budget: { isNot: null },
      },
    });
    return s ? this.report(s.id) : null;
  }

  /**
   * The budget against the journal: the whole semester, or only [month] ("YYYY-MM", one of its
   * months), with that month's planned amounts, actuals and advice.
   */
  async report(semesterId: string, month?: string) {
    const semester = await this.semesters.findOrFail(semesterId);
    const budget = await this.prisma.budget.findUnique({
      where: { semesterId },
      include: { lines: true, createdBy: { select: { fullName: true } } },
    });
    if (!budget) throw new NotFoundException('This semester has no budget yet');
    const from = formatDateOnly(semester.startDate);
    const to = formatDateOnly(semester.endDate);
    const semesterMonths = monthsBetween(from, to);
    if (month && !semesterMonths.includes(month))
      throw new BadRequestException(
        `${month} is not a month of ${semester.label}`,
      );
    const months = month ? [month] : semesterMonths;

    const planned: MonthAmounts = new Map();
    for (const l of budget.lines) {
      const m = formatDateOnly(l.month).slice(0, 7);
      if (!planned.has(l.accountId)) planned.set(l.accountId, new Map());
      planned.get(l.accountId)!.set(m, l.amount);
    }
    const lines = await this.prisma.journalLine.findMany({
      where: {
        account: { classification: { in: PNL } },
        entry: {
          entryDate: { gte: semester.startDate, lte: semester.endDate },
        },
      },
      select: {
        accountId: true,
        debit: true,
        credit: true,
        account: { select: { classification: true } },
        entry: { select: { entryDate: true } },
      },
    });
    const actual: MonthAmounts = new Map();
    for (const l of lines) {
      const m = formatDateOnly(l.entry.entryDate).slice(0, 7);
      if (!actual.has(l.accountId)) actual.set(l.accountId, new Map());
      const byMonth = actual.get(l.accountId)!;
      byMonth.set(
        m,
        (byMonth.get(m) ?? ZERO).plus(
          signedAmount(l.account.classification, l.debit, l.credit),
        ),
      );
    }
    const accounts = await this.budgetable();
    const report = buildBudgetReport({
      months,
      today: this.today(),
      accounts,
      planned,
      actual,
    });
    return {
      semester: {
        id: semester.id,
        label: semester.label,
        startDate: from,
        endDate: to,
        number: semesterNumberFrom(semester.label, from),
      },
      term: termLabel(termStartYear(from)),
      /** Every month of the semester (for the month picker); `months` is what this report covers. */
      semesterMonths,
      month: month ?? null,
      sourceFileName: budget.sourceFileName,
      createdBy: budget.createdBy.fullName,
      updatedAt: budget.updatedAt,
      ...report,
    };
  }

  async history(semesterId: string, accountId?: string) {
    const budget = await this.prisma.budget.findUnique({
      where: { semesterId },
    });
    if (!budget) throw new NotFoundException('This semester has no budget yet');
    const rows = await this.prisma.budgetChange.findMany({
      where: { budgetId: budget.id, accountId },
      include: {
        account: { select: { id: true, name: true } },
        changedBy: { select: { fullName: true } },
      },
      orderBy: [{ changedAt: 'desc' }, { id: 'asc' }],
      take: 500,
    });
    return rows.map((c) => ({
      id: c.id,
      account: c.account,
      month: formatDateOnly(c.month).slice(0, 7),
      oldAmount: c.oldAmount?.toFixed(3) ?? null,
      newAmount: c.newAmount.toFixed(3),
      reason: c.reason,
      source: c.source,
      changedBy: c.changedBy.fullName,
      changedAt: c.changedAt,
    }));
  }
}
