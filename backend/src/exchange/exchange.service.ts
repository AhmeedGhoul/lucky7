import { Injectable, NotFoundException } from '@nestjs/common';
import { ExchangeDirection, ExchangeSyncRun, Prisma } from '@prisma/client';
import { ApprovalsService } from '../approvals/approvals.service';
import { addDays, parseDateOnly, todayIn } from '../common/dates';
import { PrismaService } from '../prisma/prisma.service';
import {
  ListParticipantsQueryDto,
  ListPaymentsByDateQueryDto,
  ListSyncRunsQueryDto,
} from './dto/exchange.dto';
import {
  compareParticipants,
  inMonth,
  inDateRange,
  programmeCounts,
  programmeGroupOf,
} from './list-filters';
import { collectionAmounts } from './payment-status';

const include = {
  collection: {
    include: {
      payments: {
        include: {
          collectedByMember: { select: { id: true, fullName: true } },
          _count: { select: { attachments: true } },
        },
        orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
      },
      revenueAccount: true,
      feeRate: true,
      contractHolder: { select: { id: true, fullName: true, type: true } },
      reapprovedBy: { select: { id: true, fullName: true } },
    },
  },
} satisfies Prisma.ExchangeParticipantInclude;
type Row = Prisma.ExchangeParticipantGetPayload<{ include: typeof include }>;

const day = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : null);

/** V35: an OGX application accepted in GIS and not (yet) approved: the forecast, never counted as approved. */
export function isForecast(r: {
  direction: ExchangeDirection;
  dateApproved: Date | null;
}): boolean {
  return r.direction === ExchangeDirection.OGX && r.dateApproved === null;
}

/** V35: the participants counted everywhere (approved OGX, realized ICX): never the forecast. */
export const COUNTED_PARTICIPANTS: Prisma.ExchangeParticipantWhereInput = {
  OR: [{ direction: ExchangeDirection.ICX }, { dateApproved: { not: null } }],
};

function amountsOf(r: Row) {
  return collectionAmounts(
    r.collection?.expectedAmount ?? null,
    r.collection?.payments ?? [],
    !!r.collection?.reapprovedAt,
  );
}

function toListItem(r: Row) {
  return {
    id: r.id,
    applicationId: r.applicationId,
    fullName: r.fullName,
    direction: r.direction,
    category: r.category,
    duration: r.duration,
    gisStatus: r.gisStatus,
    dateApproved: r.dateApproved,
    dateRealized: r.dateRealized,
    // V35: accepted (not yet approved) OGX: the forecast.
    dateAccepted: r.dateAccepted,
    leftAcceptedAt: r.leftAcceptedAt,
    accepted: isForecast(r),
    // V37: GIS's precise step (matched = accepted by host, accepted = EP accepted the offer,
    // approved_ep_manager = accepted by home).
    gisStage: r.gisStage,
    needsReview: r.needsReview,
    reviewReasons: r.reviewReasons,
    personId: r.personId,
    reapproved: !!r.collection?.reapprovedAt,
    reportedToNc: r.collection?.reportedToNc ?? false,
    ...amountsOf(r),
  };
}

function toDetail(r: Row, entryByPayment: Map<string, string> = new Map()) {
  return {
    ...toListItem(r),
    gisPersonId: r.gisPersonId,
    programme: r.programme,
    homeLc: r.homeLc,
    homeMc: r.homeMc,
    hostLc: r.hostLc,
    opportunityId: r.opportunityId,
    opportunityTitle: r.opportunityTitle,
    gisCreatedAt: r.gisCreatedAt,
    slotStart: day(r.slotStart),
    slotEnd: day(r.slotEnd),
    experienceEnd: day(r.experienceEnd),
    firstSeenAt: r.firstSeenAt,
    lastSeenAt: r.lastSeenAt,
    collection: r.collection && {
      id: r.collection.id,
      contractSigned: r.collection.contractSigned,
      contractHolder: r.collection.contractHolder,
      // V22
      reapprovedAt: r.collection.reapprovedAt,
      reapprovedBy: r.collection.reapprovedBy,
      reportedToNcAt: r.collection.reportedToNcAt,
      revenueAccount: r.collection.revenueAccount && {
        id: r.collection.revenueAccount.id,
        name: r.collection.revenueAccount.name,
        classification: r.collection.revenueAccount.classification,
      },
      feeRateId: r.collection.feeRateId,
      payments: r.collection.payments.map((p) => ({
        id: p.id,
        amount: p.amount.toFixed(3),
        date: day(p.date),
        method: p.method,
        collectedByMember: p.collectedByMember,
        description: p.description,
        responsibleUserId: p.responsibleUserId,
        journalEntryId: entryByPayment.get(p.id) ?? null,
        reversedAt: p.reversedAt,
        reversalReason: p.reversalReason,
        attachmentCount: p._count.attachments,
        hasProof: p._count.attachments > 0,
      })),
    },
  };
}

const PAYMENTS_BY_DATE_CAP = 500;

/** Totals of a filtered list. "To be set" rows add only what was paid. */
function summarize(rows: ReturnType<typeof toListItem>[]) {
  const sum = (pick: (r: (typeof rows)[number]) => string | null) =>
    rows
      .reduce((s, r) => s.plus(pick(r) ?? 0), new Prisma.Decimal(0))
      .toFixed(3);
  return {
    expected: sum((r) => r.expected),
    paid: sum((r) => r.paid),
    outstanding: sum((r) => r.outstanding),
  };
}

/** A sync-log row as the API returns it: window bounds as plain dates. */
export function toRunView(r: ExchangeSyncRun) {
  return { ...r, windowFrom: day(r.windowFrom), windowTo: day(r.windowTo) };
}

/** Read side of the exchange module. `raw` GIS payloads are never returned. */
@Injectable()
export class ExchangeService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly approvals: ApprovalsService,
  ) {}

  /**
   * V35/V37: the OGX forecast of the current month (Tunis time; accepted by host this month),
   * newest acceptance first. `accepted`: still accepted in GIS; `left`: accepted this month, no
   * longer accepted, never approved, but something was paid (a refund to look at). The summary
   * counts what is still accepted (`thisMonth` equals `count`: kept for older apps).
   */
  async listAccepted(today: Date) {
    const month = todayIn(today).slice(0, 7);
    const rows = (
      await this.prisma.exchangeParticipant.findMany({
        where: {
          direction: ExchangeDirection.OGX,
          dateApproved: null,
          dateAccepted: {
            gte: new Date(`${addDays(`${month}-01`, -1)}T00:00:00Z`),
          },
        },
        include,
        orderBy: [{ dateAccepted: 'desc' }, { id: 'asc' }],
      })
    ).filter(
      (r) => r.dateAccepted && todayIn(r.dateAccepted).slice(0, 7) === month,
    );
    const items = rows.map(toListItem);
    const accepted = items.filter((r) => !r.leftAcceptedAt);
    const left = items.filter(
      (r) => r.leftAcceptedAt && new Prisma.Decimal(r.paid).gt(0),
    );
    return {
      month,
      accepted,
      left,
      summary: {
        ...summarize(accepted),
        count: accepted.length,
        thisMonth: accepted.length,
      },
    };
  }

  async list(q: ListParticipantsQueryDto) {
    const search = q.search?.trim();
    const contains = search
      ? { contains: search, mode: 'insensitive' as const }
      : undefined;
    const base: Prisma.ExchangeParticipantWhereInput = {
      AND: [COUNTED_PARTICIPANTS],
      category: q.category,
      duration: q.duration,
      needsReview: q.needsReview,
      personId: q.personId,
      OR: contains
        ? [
            { fullName: contains },
            { applicationId: contains },
            { opportunityTitle: contains },
          ]
        : undefined,
    };
    const orderBy: Prisma.ExchangeParticipantOrderByWithRelationInput[] = [
      { firstSeenAt: 'desc' },
      { id: 'asc' },
    ];
    const skip = (q.page - 1) * q.pageSize;

    // Status, summary and counts are computed from payments, so they are worked out after loading
    // (one LC: a few hundred rows a year).
    const rows = (
      await this.prisma.exchangeParticipant.findMany({
        where: base,
        include,
        orderBy,
      })
    )
      .map(toListItem)
      .filter((r) => !q.paymentStatus || r.status === q.paymentStatus)
      .filter((r) => !q.month || inMonth(r, q.month))
      .filter((r) => inDateRange(r, q.dateFrom, q.dateTo))
      .sort(compareParticipants);
    const counts = {
      OGX: rows.filter((r) => r.direction === 'OGX').length,
      ICX: rows.filter((r) => r.direction === 'ICX').length,
    };
    const directional = q.direction
      ? rows.filter((r) => r.direction === q.direction)
      : rows;
    const all = q.programme
      ? directional.filter((r) => programmeGroupOf(r.category) === q.programme)
      : directional;
    return {
      items: all.slice(skip, skip + q.pageSize),
      page: q.page,
      pageSize: q.pageSize,
      total: all.length,
      summary: summarize(all),
      counts,
      // GV / GT tab counts of the chosen direction (V11).
      programmeCounts: programmeCounts(directional),
    };
  }

  /** Payments by date for the Transactions list (read-only rows; they never touch its totals). */
  async paymentsByDate(q: ListPaymentsByDateQueryDto) {
    const rows = await this.prisma.exchangePayment.findMany({
      where: {
        date: {
          gte: q.dateFrom ? parseDateOnly(q.dateFrom) : undefined,
          lte: q.dateTo ? parseDateOnly(q.dateTo) : undefined,
        },
      },
      include: {
        collectedByMember: { select: { id: true, fullName: true } },
        collection: {
          select: {
            participant: {
              select: {
                id: true,
                fullName: true,
                direction: true,
                category: true,
              },
            },
          },
        },
      },
      orderBy: [{ date: 'desc' }, { createdAt: 'desc' }],
      take: PAYMENTS_BY_DATE_CAP,
    });
    return {
      items: rows.map((p) => ({
        id: p.id,
        amount: p.amount.toFixed(3),
        date: day(p.date),
        method: p.method,
        collectedByMember: p.collectedByMember,
        reversedAt: p.reversedAt,
        participant: p.collection.participant,
      })),
      truncated: rows.length === PAYMENTS_BY_DATE_CAP,
    };
  }

  async get(id: string) {
    const r = await this.prisma.exchangeParticipant.findUnique({
      where: { id },
      include,
    });
    if (!r) throw new NotFoundException('Exchange participant not found');
    const entries = await this.prisma.journalEntry.findMany({
      where: {
        sourceType: 'EXCHANGE_PAYMENT',
        sourceId: { in: r.collection?.payments.map((p) => p.id) ?? [] },
        reversesEntryId: null,
      },
      select: { id: true, sourceId: true },
    });
    return {
      ...toDetail(r, new Map(entries.map((e) => [e.sourceId, e.id]))),
      // V17: a Finance Manager's payments / contract answers waiting for VP Finance.
      pendingApprovals: await this.approvals.pendingForParticipant(id),
    };
  }

  async syncRuns(q: ListSyncRunsQueryDto) {
    const where: Prisma.ExchangeSyncRunWhereInput = { stream: q.stream };
    const [total, items, states] = await Promise.all([
      this.prisma.exchangeSyncRun.count({ where }),
      this.prisma.exchangeSyncRun.findMany({
        where,
        orderBy: [{ startedAt: 'desc' }, { id: 'asc' }],
        skip: (q.page - 1) * q.pageSize,
        take: q.pageSize,
      }),
      this.prisma.exchangeSyncState.findMany(),
    ]);
    return {
      items: items.map(toRunView),
      page: q.page,
      pageSize: q.pageSize,
      total,
      streams: states.map((s) => ({
        stream: s.stream,
        watermark: s.watermark,
        lastSuccessAt: s.lastSuccessAt,
      })),
    };
  }
}
