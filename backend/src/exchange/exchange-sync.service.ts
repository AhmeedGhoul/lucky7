import { Inject, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  AuditSource,
  ExchangeDirection,
  ExchangeSyncRun,
  ExchangeSyncStatus,
  ExchangeSyncTrigger,
  PersonType,
  Prisma,
} from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import { Clock } from '../common/clock';
import { PrismaService } from '../prisma/prisma.service';
import { pickFeeRate, FeeRateRow } from './fee-lookup';
import { GisClient } from './gis.client';
import { GIS_CLIENT } from './exchange.tokens';
import {
  isStatusRegression,
  mapApplication,
  MappedApplication,
  REVIEW,
} from './map-application';
import { redactSecret } from './redact-secret';
import { REVENUE_ACCOUNT_BY_CATEGORY } from './revenue-mapping';
import { maxObserved, nextWatermark, syncWindow } from './window';

export const STREAM_ORDER: ExchangeDirection[] = ['OGX', 'ICX'];
const LOCK_TX_TIMEOUT_MS = 30 * 60_000;

type Outcome = 'inserted' | 'updated' | 'unchanged';

/** The GIS fields the sync may refresh on an existing participant. Nothing else is touched. */
const GIS_FIELDS = [
  'gisPersonId',
  'fullName',
  'programme',
  'category',
  'duration',
  'gisStatus',
  'homeLc',
  'homeMc',
  'hostLc',
  'opportunityId',
  'opportunityTitle',
  'dateApproved',
  'dateRealized',
  'gisCreatedAt',
  'slotStart',
  'slotEnd',
  'experienceEnd',
] as const;

function same(a: unknown, b: unknown): boolean {
  if (a instanceof Date || b instanceof Date)
    return (
      a instanceof Date && b instanceof Date && a.getTime() === b.getTime()
    );
  return a === b;
}

/**
 * GIS exchange sync (gap analysis §5). OGX and ICX are separate streams, each with its own
 * advisory lock, watermark and log row. The sync only writes GIS data and amount-due records;
 * it never posts to the ledger: being approved or realized is not income.
 */
@Injectable()
export class ExchangeSyncService {
  private readonly logger = new Logger(ExchangeSyncService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    private readonly config: ConfigService,
    @Inject(GIS_CLIENT) private readonly gis: GisClient | null,
  ) {}

  get enabled(): boolean {
    return (
      this.config.get<boolean>('EXCHANGE_SYNC_ENABLED') === true && !!this.gis
    );
  }

  /** Runs OGX then ICX. A failure in one stream does not stop the other. */
  async runAll(
    trigger: ExchangeSyncTrigger,
    triggeredById: string | null = null,
  ): Promise<ExchangeSyncRun[]> {
    const runs: ExchangeSyncRun[] = [];
    for (const stream of STREAM_ORDER)
      runs.push(await this.runStream(stream, trigger, triggeredById));
    return runs;
  }

  async runStream(
    stream: ExchangeDirection,
    trigger: ExchangeSyncTrigger,
    triggeredById: string | null = null,
  ): Promise<ExchangeSyncRun> {
    const run = await this.prisma.exchangeSyncRun.create({
      data: {
        stream,
        trigger,
        status: ExchangeSyncStatus.RUNNING,
        triggeredById,
      },
    });
    try {
      // The advisory lock lives as long as this (otherwise empty) transaction.
      const locked = await this.prisma.$transaction(
        async (lockTx) => {
          const rows = await lockTx.$queryRaw<{ locked: boolean }[]>`
            SELECT pg_try_advisory_xact_lock(hashtext(${`exchange-sync:${stream}`})) AS locked`;
          if (!rows[0]?.locked) return false;
          await this.sync(stream, run.id, triggeredById);
          return true;
        },
        { timeout: LOCK_TX_TIMEOUT_MS, maxWait: 10_000 },
      );
      if (!locked)
        return await this.finish(run.id, ExchangeSyncStatus.SKIPPED_LOCKED, {
          error: 'Another sync of this stream is running',
        });
      return await this.prisma.exchangeSyncRun.findUniqueOrThrow({
        where: { id: run.id },
      });
    } catch (e) {
      const message = this.safeMessage(e);
      this.logger.error(`Exchange sync ${stream} failed: ${message}`);
      return this.finish(run.id, ExchangeSyncStatus.FAILED, { error: message });
    }
  }

  private async sync(
    stream: ExchangeDirection,
    runId: string,
    triggeredById: string | null,
  ): Promise<void> {
    if (!this.gis) throw new Error('GIS sync is not configured');
    const now = this.clock.now();
    const state = await this.prisma.exchangeSyncState.findUnique({
      where: { stream },
    });
    const window = syncWindow(
      state?.watermark ?? null,
      now,
      this.config.get<number>('EXCHANGE_SYNC_OVERLAP_HOURS', 48),
    );
    await this.prisma.exchangeSyncRun.update({
      where: { id: runId },
      data: {
        windowFrom: new Date(`${window.from}T00:00:00.000Z`),
        windowTo: new Date(`${window.to}T00:00:00.000Z`),
      },
    });

    // 1. Fetch every page first: a failure on any page writes nothing and keeps the watermark.
    const rows = [];
    let pages = 0;
    for (let page = 1, total = 1; page <= total; page++) {
      const res = await this.gis.fetchPage(stream, window, page);
      pages++;
      total = res.totalPages;
      rows.push(...res.data);
    }

    // 2. Map and dedupe by Application ID (the last copy wins).
    let flagged = 0;
    const byId = new Map<string, MappedApplication>();
    for (const row of rows) {
      const m = mapApplication(row, stream);
      if (!m) flagged++;
      else byId.set(m.applicationId, m);
    }

    // 3. Upsert.
    const rates = await this.prisma.exchangeFeeRate.findMany();
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { name: { in: Object.values(REVENUE_ACCOUNT_BY_CATEGORY) } },
      select: { id: true, name: true },
    });
    const accountByName = new Map(accounts.map((a) => [a.name, a.id]));
    const counts = { inserted: 0, updated: 0, unchanged: 0 };
    for (const m of byId.values()) {
      const { outcome, needsReview } = await this.upsert(
        m,
        rates,
        accountByName,
        now,
        triggeredById,
      );
      counts[outcome]++;
      if (needsReview) flagged++;
    }

    // 4. Watermark = max date observed in the results, saved only now that everything succeeded.
    const watermark = nextWatermark(
      state?.watermark ?? null,
      maxObserved([...byId.values()].map((m) => m.streamDate)),
    );
    await this.prisma.exchangeSyncState.upsert({
      where: { stream },
      create: { stream, watermark, lastSuccessAt: now },
      update: { watermark, lastSuccessAt: now },
    });
    await this.finish(runId, ExchangeSyncStatus.SUCCESS, {
      pages,
      fetched: rows.length,
      flagged,
      ...counts,
    });
  }

  private async upsert(
    m: MappedApplication,
    rates: FeeRateRow[],
    accountByName: Map<string, string>,
    now: Date,
    actorUserId: string | null,
  ): Promise<{ outcome: Outcome; needsReview: boolean }> {
    const { reviewReasons, applicationId, direction } = m;
    const gis = Object.fromEntries(GIS_FIELDS.map((k) => [k, m[k]])) as Pick<
      MappedApplication,
      (typeof GIS_FIELDS)[number]
    >;
    const raw = m.raw as unknown as Prisma.InputJsonValue;
    return this.prisma.$transaction(async (tx) => {
      const existing = await tx.exchangeParticipant.findUnique({
        where: { applicationId },
      });

      if (!existing) {
        const personId = await this.personFor(tx, m, actorUserId);
        const fee = pickFeeRate(rates, m.category, m.duration, m.streamDate);
        const reasons = [...reviewReasons];
        if (!fee) reasons.push(REVIEW.FEE_TO_BE_SET);
        const created = await tx.exchangeParticipant.create({
          data: {
            applicationId,
            direction,
            ...gis,
            raw,
            needsReview: reasons.length > 0,
            reviewReasons: reasons,
            lastSeenAt: now,
            personId,
            // The amount-due record. It never posts (spec §7.1).
            collection: {
              create: {
                expectedAmount: fee?.amount ?? null,
                feeRateId: fee?.id ?? null,
                revenueAccountId: m.category
                  ? (accountByName.get(
                      REVENUE_ACCOUNT_BY_CATEGORY[m.category],
                    ) ?? null)
                  : null,
              },
            },
          },
          include: { collection: true },
        });
        await this.audit.record(
          {
            actorUserId,
            action: 'exchange_participant.created',
            entityType: 'ExchangeParticipant',
            entityId: created.id,
            after: redact({ ...created, raw: undefined }),
            source: AuditSource.API_SYNC,
          },
          tx,
        );
        return { outcome: 'inserted', needsReview: reasons.length > 0 };
      }

      // Existing: refresh GIS fields and status only. Collections and payments are never touched.
      const reasons = new Set(
        existing.reviewReasons.filter(
          (r) =>
            r !== REVIEW.UNKNOWN_PROGRAMME && r !== REVIEW.UNKNOWN_DURATION,
        ),
      );
      for (const r of reviewReasons) reasons.add(r);
      if (isStatusRegression(existing.gisStatus, m.gisStatus))
        reasons.add(REVIEW.STATUS_REGRESSED);
      const nextReasons = [...reasons];

      const changed: Record<string, unknown> = {};
      const before: Record<string, unknown> = {};
      for (const k of GIS_FIELDS) {
        if (!same(existing[k], gis[k])) {
          changed[k] = gis[k];
          before[k] = existing[k];
        }
      }
      const reasonsChanged =
        nextReasons.length !== existing.reviewReasons.length ||
        nextReasons.some((r) => !existing.reviewReasons.includes(r));
      if (reasonsChanged) {
        changed.reviewReasons = nextReasons;
        changed.needsReview = nextReasons.length > 0 || existing.needsReview;
        before.reviewReasons = existing.reviewReasons;
        before.needsReview = existing.needsReview;
      }

      const isChange = Object.keys(changed).length > 0;
      await tx.exchangeParticipant.update({
        where: { id: existing.id },
        data: {
          ...changed,
          ...(isChange ? { raw } : {}),
          lastSeenAt: now,
        },
      });
      if (!isChange)
        return { outcome: 'unchanged', needsReview: existing.needsReview };
      await this.audit.record(
        {
          actorUserId,
          action: 'exchange_participant.updated',
          entityType: 'ExchangeParticipant',
          entityId: existing.id,
          before: redact(before),
          after: redact(changed),
          source: AuditSource.API_SYNC,
        },
        tx,
      );
      return {
        outcome: 'updated',
        needsReview:
          (changed.needsReview as boolean | undefined) ?? existing.needsReview,
      };
    });
  }

  /** A19: the participant's Person (type OTHER), reused by GIS person id when it exists. */
  private async personFor(
    tx: Prisma.TransactionClient,
    m: MappedApplication,
    actorUserId: string | null,
  ): Promise<string> {
    const found = await tx.person.findUnique({
      where: { gisPersonId: m.gisPersonId },
    });
    if (found) return found.id;
    const person = await tx.person.create({
      data: {
        type: PersonType.OTHER,
        fullName: m.fullName,
        gisPersonId: m.gisPersonId,
      },
    });
    await this.audit.record(
      {
        actorUserId,
        action: 'person.created',
        entityType: 'Person',
        entityId: person.id,
        after: redact(person),
        source: AuditSource.API_SYNC,
      },
      tx,
    );
    return person.id;
  }

  private finish(
    id: string,
    status: ExchangeSyncStatus,
    data: Partial<
      Pick<
        ExchangeSyncRun,
        | 'pages'
        | 'fetched'
        | 'inserted'
        | 'updated'
        | 'unchanged'
        | 'flagged'
        | 'error'
      >
    >,
  ): Promise<ExchangeSyncRun> {
    return this.prisma.exchangeSyncRun.update({
      where: { id },
      data: { ...data, status, finishedAt: this.clock.now() },
    });
  }

  /** An error message safe to log and store: short, and never containing the token. */
  private safeMessage(e: unknown): string {
    const raw = e instanceof Error ? e.message : String(e);
    return redactSecret(raw, this.config.get<string>('EXPA_API_TOKEN')).slice(
      0,
      500,
    );
  }
}
