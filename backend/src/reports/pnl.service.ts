import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AccountClassification, Prisma } from '@prisma/client';
import { PNL_CLASSIFICATIONS } from '../chart-of-accounts/chart-of-accounts.builder';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly } from '../common/dates';
import {
  decodeCursor,
  journalLineKey,
  journalLineOrder,
  journalLinesAfter,
  toPage,
} from '../common/pagination';
import {
  exchangeParticipantIds,
  participantIdOf,
} from '../exchange/participant-links';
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
const CASH_KEYS = ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const;

/** Money in each treasury place at the end of the P&L period (shown beside the P&L, never in it). */
export interface PnlCash {
  asOf: string;
  locations: Record<(typeof CASH_KEYS)[number], string>;
  total: string;
}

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

  async report(query: PnlQueryDto): Promise<PnlReport & { cash: PnlCash }> {
    const range = await this.range(query);
    const cash = await this.cashAt(range.to);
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
    const report = buildPnlReport(
      range,
      sums.map((s) => ({
        accountId: s.accountId,
        debit: s._sum.debit ?? ZERO,
        credit: s._sum.credit ?? ZERO,
      })),
      accounts,
      { includeZero: query.includeZero },
    );
    return { ...report, cash };
  }

  /** Bank 1, Bank 2 and Petty Cash balances at the end of [asOf] (inclusive), from journal lines. */
  async cashAt(asOf: string): Promise<PnlCash> {
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { systemKey: { in: [...CASH_KEYS] } },
      select: { id: true, systemKey: true },
    });
    const sums = await this.prisma.journalLine.groupBy({
      by: ['accountId'],
      where: {
        accountId: { in: accounts.map((a) => a.id) },
        entry: { entryDate: { lte: parseDateOnly(asOf) } },
      },
      _sum: { debit: true, credit: true },
    });
    const locations = Object.fromEntries(
      CASH_KEYS.map((k) => [k, ZERO.toFixed(3)]),
    ) as PnlCash['locations'];
    let total = ZERO;
    for (const a of accounts) {
      const s = sums.find((x) => x.accountId === a.id);
      const bal = (s?._sum.debit ?? ZERO).minus(s?._sum.credit ?? ZERO);
      locations[a.systemKey as keyof PnlCash['locations']] = bal.toFixed(3);
      total = total.plus(bal);
    }
    return { asOf, locations, total: total.toFixed(3) };
  }

  /**
   * Drill-down from a whole P&L section (all revenue, all direct costs…): every journal line
   * of every account in it, newest first, with the account on each line and per-account totals.
   */
  async sectionEntries(section: string, query: PnlEntriesQueryDto) {
    const classification = section as AccountClassification;
    if (!PNL_CLASSIFICATIONS.has(classification))
      throw new BadRequestException(`"${section}" is not a P&L section`);
    const range = await this.range(query);
    const cursor = query.cursor ? decodeCursor(query.cursor) : undefined;
    const inRange: Prisma.JournalLineWhereInput = {
      account: { classification },
      entry: { entryDate: rangeFilter(range) },
    };
    const [sums, lines, names] = await Promise.all([
      this.prisma.journalLine.groupBy({
        by: ['accountId'],
        where: inRange,
        _sum: { debit: true, credit: true },
      }),
      this.prisma.journalLine.findMany({
        where: cursor ? { AND: [inRange, journalLinesAfter(cursor)] } : inRange,
        include: { entry: true, account: { select: { id: true, name: true } } },
        orderBy: journalLineOrder,
        take: query.limit + 1,
      }),
      this.prisma.chartOfAccount.findMany({
        where: { classification, isPostable: true },
        select: { id: true, name: true, sortOrder: true },
        orderBy: { sortOrder: 'asc' },
      }),
    ]);
    const amountOf = (d: Prisma.Decimal | null, c: Prisma.Decimal | null) =>
      signedAmount(classification, d ?? ZERO, c ?? ZERO);
    const accounts = names
      .map((a) => {
        const s = sums.find((x) => x.accountId === a.id);
        return {
          id: a.id,
          name: a.name,
          amount: s ? amountOf(s._sum.debit, s._sum.credit) : null,
        };
      })
      .filter((a) => a.amount !== null && !a.amount.isZero())
      .map((a) => ({ id: a.id, name: a.name, amount: a.amount!.toFixed(3) }));
    const total = sums.reduce(
      (t, s) => t.plus(amountOf(s._sum.debit, s._sum.credit)),
      ZERO,
    );
    const participants = await exchangeParticipantIds(
      this.prisma,
      lines.map((l) => l.entry),
    );
    const page = toPage(lines, query.limit, journalLineKey, (l) => ({
      date: formatDateOnly(l.entry.entryDate),
      entryId: l.entry.id,
      description: l.entry.description,
      sourceType: l.entry.sourceType,
      sourceId: l.entry.sourceId,
      participantId: participantIdOf(participants, l.entry),
      isReversal: l.entry.reversesEntryId !== null,
      account: l.account,
      debit: l.debit.toFixed(3),
      credit: l.credit.toFixed(3),
      amount: signedAmount(classification, l.debit, l.credit).toFixed(3),
    }));
    return {
      range,
      section: classification,
      total: total.toFixed(3),
      accounts,
      ...page,
    };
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
    const participants = await exchangeParticipantIds(
      this.prisma,
      lines.map((l) => l.entry),
    );
    const page = toPage(lines, query.limit, journalLineKey, (l) => ({
      date: formatDateOnly(l.entry.entryDate),
      entryId: l.entry.id,
      description: l.entry.description,
      sourceType: l.entry.sourceType,
      sourceId: l.entry.sourceId,
      // Exchange payments open their participant in Operations (VP §10).
      participantId: participantIdOf(participants, l.entry),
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
