import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AccountClassification,
  JournalSourceType,
  NormalBalance,
  Prisma,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { Clock } from '../common/clock';
import { parseDateOnly, todayIn } from '../common/dates';
import { PNL_CLASSIFICATIONS } from '../chart-of-accounts/chart-of-accounts.builder';
import { PrismaService } from '../prisma/prisma.service';
import {
  LedgerValidationError,
  LineInput,
  normalizeAndValidateLines,
} from './ledger.validation';

export interface PostEntryInput {
  entryDate: Date;
  description: string;
  sourceType: JournalSourceType;
  sourceId: string;
  createdById: string | null;
  lines: LineInput[];
}

export interface BalanceOptions {
  personId?: string;
  /** Inclusive entry-date bounds. */
  from?: Date;
  to?: Date;
}

export interface PnlSummary {
  grossRevenue: Prisma.Decimal;
  contraRevenue: Prisma.Decimal;
  netRevenue: Prisma.Decimal;
  expenses: Prisma.Decimal;
  net: Prisma.Decimal;
}

const entryWithLines = { lines: true } satisfies Prisma.JournalEntryInclude;
export type JournalEntryWithLines = Prisma.JournalEntryGetPayload<{
  include: typeof entryWithLines;
}>;

const ZERO = new Prisma.Decimal(0);

/**
 * The ONLY code allowed to write journal entries.
 * Every method runs inside a database transaction; pass `tx` to join the caller's transaction
 * (e.g. "mark transaction Done" + "post its entry" must succeed or fail together).
 */
@Injectable()
export class LedgerService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  async postEntry(
    input: PostEntryInput,
    tx?: Prisma.TransactionClient,
  ): Promise<JournalEntryWithLines> {
    let lines;
    try {
      lines = normalizeAndValidateLines(input.lines);
    } catch (e) {
      if (e instanceof LedgerValidationError)
        throw new BadRequestException(e.message);
      throw e;
    }

    return this.inTransaction(tx, async (db) => {
      await this.assertAccountsUsable(db, lines);
      const entry = await db.journalEntry.create({
        data: {
          entryDate: input.entryDate,
          description: input.description,
          sourceType: input.sourceType,
          sourceId: input.sourceId,
          createdById: input.createdById,
          lines: { create: lines },
        },
        include: entryWithLines,
      });
      await this.audit.record(
        {
          actorUserId: input.createdById,
          action: 'journal_entry.posted',
          entityType: 'JournalEntry',
          entityId: entry.id,
          after: toAuditJson(entry),
        },
        db,
      );
      return entry;
    });
  }

  /** Posts a mirror entry (debits and credits swapped) that cancels the original. */
  async reverseEntry(
    entryId: string,
    reason: string,
    createdById: string | null,
    tx?: Prisma.TransactionClient,
  ): Promise<JournalEntryWithLines> {
    if (!reason.trim())
      throw new BadRequestException('A reversal needs a reason');

    return this.inTransaction(tx, async (db) => {
      const original = await db.journalEntry.findUnique({
        where: { id: entryId },
        include: { ...entryWithLines, reversedBy: true },
      });
      if (!original) throw new NotFoundException('Journal entry not found');
      if (original.reversesEntryId) {
        throw new BadRequestException(
          'A reversal entry cannot itself be reversed',
        );
      }
      if (original.reversedBy) {
        throw new ConflictException('This entry has already been reversed');
      }

      const reversal = await db.journalEntry.create({
        data: {
          // Dated today in the LC's timezone (not the server's UTC timestamp).
          entryDate: parseDateOnly(todayIn(this.clock.now())),
          description: `Reversal: ${original.description}`,
          sourceType: original.sourceType,
          sourceId: original.sourceId,
          reversesEntryId: original.id,
          reversalReason: reason.trim(),
          createdById,
          lines: {
            create: original.lines.map((l) => ({
              accountId: l.accountId,
              personId: l.personId,
              debit: l.credit,
              credit: l.debit,
            })),
          },
        },
        include: entryWithLines,
      });
      await this.audit.record(
        {
          actorUserId: createdById,
          action: 'journal_entry.reversed',
          entityType: 'JournalEntry',
          entityId: original.id,
          after: { reversalEntryId: reversal.id, reason: reason.trim() },
        },
        db,
      );
      return reversal;
    });
  }

  /**
   * Balance of one account, shown in its natural direction
   * (e.g. Bank 1 = debits − credits; Owed to members = credits − debits).
   */
  async accountBalance(
    systemKey: string,
    opts: BalanceOptions = {},
    tx: Prisma.TransactionClient = this.prisma,
  ): Promise<Prisma.Decimal> {
    const account = await tx.chartOfAccount.findUnique({
      where: { systemKey },
    });
    if (!account) throw new NotFoundException(`Account ${systemKey} not found`);
    return this.balanceIn(tx, account, opts);
  }

  /**
   * Balance of an account computed from journal lines, inside the caller's transaction
   * (so a balance check sees the caller's own uncommitted lines and runs under its locks).
   */
  async balanceIn(
    tx: Prisma.TransactionClient,
    account: { id: string; normalBalance: NormalBalance },
    opts: BalanceOptions = {},
  ): Promise<Prisma.Decimal> {
    const sums = await tx.journalLine.aggregate({
      where: {
        accountId: account.id,
        personId: opts.personId,
        entry: { entryDate: { gte: opts.from, lte: opts.to } },
      },
      _sum: { debit: true, credit: true },
    });
    const debit = sums._sum.debit ?? ZERO;
    const credit = sums._sum.credit ?? ZERO;
    return account.normalBalance === NormalBalance.DEBIT
      ? debit.minus(credit)
      : credit.minus(debit);
  }

  /** P&L totals for a date range, computed only from journal lines on P&L accounts. */
  async pnlSummary(from?: Date, to?: Date): Promise<PnlSummary> {
    const grouped = await this.prisma.journalLine.groupBy({
      by: ['accountId'],
      where: {
        account: { classification: { in: [...PNL_CLASSIFICATIONS] } },
        entry: { entryDate: { gte: from, lte: to } },
      },
      _sum: { debit: true, credit: true },
    });
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { id: { in: grouped.map((g) => g.accountId) } },
      select: { id: true, classification: true },
    });
    const classOf = new Map(accounts.map((a) => [a.id, a.classification]));

    let grossRevenue = ZERO;
    let contraRevenue = ZERO;
    let expenses = ZERO;
    for (const g of grouped) {
      const debit = g._sum.debit ?? ZERO;
      const credit = g._sum.credit ?? ZERO;
      const c = classOf.get(g.accountId);
      if (c === AccountClassification.REVENUE)
        grossRevenue = grossRevenue.plus(credit.minus(debit));
      else if (c === AccountClassification.CONTRA_REVENUE)
        contraRevenue = contraRevenue.plus(debit.minus(credit));
      else expenses = expenses.plus(debit.minus(credit));
    }
    const netRevenue = grossRevenue.minus(contraRevenue);
    return {
      grossRevenue,
      contraRevenue,
      netRevenue,
      expenses,
      net: netRevenue.minus(expenses),
    };
  }

  private async assertAccountsUsable(
    db: Prisma.TransactionClient,
    lines: { accountId: string; personId: string | null }[],
  ): Promise<void> {
    const ids = [...new Set(lines.map((l) => l.accountId))];
    const accounts = await db.chartOfAccount.findMany({
      where: { id: { in: ids } },
    });
    const byId = new Map(accounts.map((a) => [a.id, a]));
    for (const line of lines) {
      const acc = byId.get(line.accountId);
      if (!acc)
        throw new BadRequestException(`Unknown account ${line.accountId}`);
      if (!acc.isPostable || !acc.isActive) {
        throw new BadRequestException(`Account "${acc.name}" is not postable`);
      }
      if (acc.requiresPerson && !line.personId) {
        throw new BadRequestException(
          `Account "${acc.name}" requires a person`,
        );
      }
    }
  }

  private async inTransaction<T>(
    tx: Prisma.TransactionClient | undefined,
    fn: (db: Prisma.TransactionClient) => Promise<T>,
  ): Promise<T> {
    try {
      return tx ? await fn(tx) : await this.prisma.$transaction(fn);
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        throw new ConflictException(
          'This source document has already been posted',
        );
      }
      throw e;
    }
  }
}

function toAuditJson(entry: JournalEntryWithLines): Prisma.InputJsonValue {
  return {
    entryDate: entry.entryDate.toISOString().slice(0, 10),
    description: entry.description,
    sourceType: entry.sourceType,
    sourceId: entry.sourceId,
    lines: entry.lines.map((l) => ({
      accountId: l.accountId,
      personId: l.personId,
      debit: l.debit.toFixed(3),
      credit: l.credit.toFixed(3),
    })),
  };
}
