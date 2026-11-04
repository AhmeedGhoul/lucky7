import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PNL_CLASSIFICATIONS } from '../chart-of-accounts/chart-of-accounts.builder';
import { Clock } from '../common/clock';
import { formatDateOnly } from '../common/dates';
import {
  decodeCursor,
  journalLineKey,
  journalLineOrder,
  journalLinesAfter,
  toPage,
} from '../common/pagination';
import { PrismaService } from '../prisma/prisma.service';
import { SemestersService } from '../semesters/semesters';
import { PnlEntriesQueryDto, PnlQueryDto } from './dto/pnl-query.dto';
import {
  PnlRange,
  rangeFilter,
  resolvePnlRange,
  SemesterRef,
} from './pnl-range';
import { buildPnlReport, PnlReport, signedAmount } from './pnl-report';

const PNL = [...PNL_CLASSIFICATIONS];
const ZERO = new Prisma.Decimal(0);

/**
 * Spec §9.1 P&L. Reads ONLY journal lines on P&L accounts, so Bank 1/2, Petty Cash and the
 * internal control accounts can never appear. Only posted (Done) events are in the journal,
 * so drafts, reminders, unpaid obligations and transfers are excluded by construction.
 */
@Injectable()
export class PnlService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly semesters: SemestersService,
    private readonly clock: Clock,
  ) {}

  async report(query: PnlQueryDto): Promise<PnlReport> {
    const range = await this.range(query);
    const [sums, accounts] = await Promise.all([
      this.prisma.journalLine.groupBy({
        by: ['accountId'],
        where: {
          account: { classification: { in: PNL } },
          entry: { entryDate: rangeFilter(range) },
        },
        _sum: { debit: true, credit: true },
      }),
      // P&L accounts plus their group nodes (group nodes share the classification of their children).
      this.prisma.chartOfAccount.findMany({
        where: { classification: { in: PNL } },
        select: {
          id: true,
          name: true,
          classification: true,
          parentId: true,
          sortOrder: true,
          isPostable: true,
        },
      }),
    ]);
    return buildPnlReport(
      range,
      sums.map((s) => ({
        accountId: s.accountId,
        debit: s._sum.debit ?? ZERO,
        credit: s._sum.credit ?? ZERO,
      })),
      accounts,
      { includeZero: query.includeZero },
    );
  }

  /** Drill-down: every journal line behind one P&L account's amount. */
  async accountEntries(accountId: string, query: PnlEntriesQueryDto) {
    const account = await this.prisma.chartOfAccount.findUnique({
      where: { id: accountId },
    });
    if (!account) throw new NotFoundException('Account not found');
    if (
      !account.isPostable ||
      !PNL_CLASSIFICATIONS.has(account.classification)
    ) {
      throw new BadRequestException(`"${account.name}" is not a P&L account`);
    }
    const range = await this.range(query);
    const cursor = query.cursor ? decodeCursor(query.cursor) : undefined;
    const inRange: Prisma.JournalLineWhereInput = {
      accountId,
      entry: { entryDate: rangeFilter(range) },
    };
    const [sums, lines] = await Promise.all([
      // The account's total for the whole range, in SQL (not from the page).
      this.prisma.journalLine.aggregate({
        where: inRange,
        _sum: { debit: true, credit: true },
      }),
      this.prisma.journalLine.findMany({
        where: cursor ? { AND: [inRange, journalLinesAfter(cursor)] } : inRange,
        include: { entry: true },
        orderBy: journalLineOrder,
        take: query.limit + 1,
      }),
    ]);
    const total = signedAmount(
      account.classification,
      sums._sum.debit ?? ZERO,
      sums._sum.credit ?? ZERO,
    );
    const page = toPage(lines, query.limit, journalLineKey, (l) => ({
      date: formatDateOnly(l.entry.entryDate),
      entryId: l.entry.id,
      description: l.entry.description,
      sourceType: l.entry.sourceType,
      sourceId: l.entry.sourceId,
      isReversal: l.entry.reversesEntryId !== null,
      debit: l.debit.toFixed(3),
      credit: l.credit.toFixed(3),
      amount: signedAmount(account.classification, l.debit, l.credit).toFixed(
        3,
      ),
    }));
    return {
      range,
      account: {
        id: account.id,
        name: account.name,
        classification: account.classification,
      },
      total: total.toFixed(3),
      ...page,
    };
  }

  private async range(query: PnlQueryDto): Promise<PnlRange> {
    let semester: SemesterRef | undefined;
    if (query.period === 'semester' && query.semesterId) {
      semester = await this.semesters.findOrFail(query.semesterId);
    }
    return resolvePnlRange(query, this.clock.now(), semester);
  }
}
