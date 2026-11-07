import { Injectable, NotFoundException } from '@nestjs/common';
import { ExchangeSyncRun, Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import {
  ListParticipantsQueryDto,
  ListSyncRunsQueryDto,
} from './dto/exchange.dto';
import { collectionAmounts } from './payment-status';

const include = {
  collection: {
    include: {
      payments: {
        include: {
          collectedByMember: { select: { id: true, fullName: true } },
        },
        orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
      },
      revenueAccount: true,
      feeRate: true,
    },
  },
} satisfies Prisma.ExchangeParticipantInclude;
type Row = Prisma.ExchangeParticipantGetPayload<{ include: typeof include }>;

const day = (d: Date | null) => (d ? d.toISOString().slice(0, 10) : null);

function amountsOf(r: Row) {
  return collectionAmounts(
    r.collection?.expectedAmount ?? null,
    r.collection?.payments ?? [],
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
    needsReview: r.needsReview,
    reviewReasons: r.reviewReasons,
    personId: r.personId,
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
      revenueAccount: r.collection.revenueAccount && {
        id: r.collection.revenueAccount.id,
        name: r.collection.revenueAccount.name,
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
      })),
    },
  };
}

/** A sync-log row as the API returns it: window bounds as plain dates. */
export function toRunView(r: ExchangeSyncRun) {
  return { ...r, windowFrom: day(r.windowFrom), windowTo: day(r.windowTo) };
}

/** Read side of the exchange module. `raw` GIS payloads are never returned. */
@Injectable()
export class ExchangeService {
  constructor(private readonly prisma: PrismaService) {}

  async list(q: ListParticipantsQueryDto) {
    const search = q.search?.trim();
    const contains = search
      ? { contains: search, mode: 'insensitive' as const }
      : undefined;
    const where: Prisma.ExchangeParticipantWhereInput = {
      direction: q.direction,
      category: q.category,
      duration: q.duration,
      needsReview: q.needsReview,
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

    if (q.paymentStatus) {
      // Status is computed from payments, so filter after loading (one LC: a few hundred rows a year).
      const all = (
        await this.prisma.exchangeParticipant.findMany({
          where,
          include,
          orderBy,
        })
      )
        .map(toListItem)
        .filter((r) => r.status === q.paymentStatus);
      return {
        items: all.slice(skip, skip + q.pageSize),
        page: q.page,
        pageSize: q.pageSize,
        total: all.length,
      };
    }
    const [total, rows] = await Promise.all([
      this.prisma.exchangeParticipant.count({ where }),
      this.prisma.exchangeParticipant.findMany({
        where,
        include,
        orderBy,
        skip,
        take: q.pageSize,
      }),
    ]);
    return {
      items: rows.map(toListItem),
      page: q.page,
      pageSize: q.pageSize,
      total,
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
    return toDetail(r, new Map(entries.map((e) => [e.sourceId, e.id])));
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
