import {
  BadRequestException,
  Inject,
  Injectable,
  Logger,
} from '@nestjs/common';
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
import { addDays, todayIn } from '../common/dates';
import { PrismaService } from '../prisma/prisma.service';
import { pickFeeRate, FeeRateRow } from './fee-lookup';
import { GisClient } from './gis.client';
import { GIS_CLIENT } from './exchange.tokens';
import {
  isNegativeStatus,
  isStatusRegression,
  mapApplication,
  MappedApplication,
  REVIEW,
} from './map-application';
import { redactSecret } from './redact-secret';
import { REVENUE_ACCOUNT_BY_CATEGORY } from './revenue-mapping';
import {
  firstOfMonth,
  maxObserved,
  monthWindow,
  nextWatermark,
  SyncWindow,
  syncWindow,
} from './window';

export const STREAM_ORDER: ExchangeDirection[] = ['OGX', 'ICX'];
const LOCK_TX_TIMEOUT_MS = 30 * 60_000;
/** A month loaded this recently is not fetched again (V13). */
const MONTH_REUSE_MS = 10 * 60_000;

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
  'dateAccepted',
  'gisStage',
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

  /**
   * Runs OGX then ICX. A failure in one stream does not stop the other.
   * [window]: a fixed date range (a month load, V13) instead of the watermark window.
   */
  async runAll(
    trigger: ExchangeSyncTrigger,
    triggeredById: string | null = null,
    window?: SyncWindow,
  ): Promise<ExchangeSyncRun[]> {
    const runs: ExchangeSyncRun[] = [];
    for (const stream of STREAM_ORDER)
      runs.push(await this.runStream(stream, trigger, triggeredById, window));
    return runs;
  }

  /**
   * V13: loads one month ("YYYY-MM") from GIS, for both streams, when the Operations list shows
   * it. Same insert / update rules as any sync; the watermark only ever moves forward, so the
   * hourly sync is not disturbed. A month loaded successfully in the last 10 minutes is not
   * fetched again (the month bar can be tapped quickly). Never a future month.
   */
  async runMonth(
    month: string,
    triggeredById: string,
  ): Promise<{ runs: ExchangeSyncRun[]; reused: boolean }> {
    const window = monthWindow(month);
    if (window.from > todayIn(this.clock.now()))
      throw new BadRequestException('This month has not started yet');
    const since = new Date(this.clock.now().getTime() - MONTH_REUSE_MS);
    const from = new Date(`${window.from}T00:00:00.000Z`);
    const to = new Date(`${window.to}T00:00:00.000Z`);
    const recent = await Promise.all(
      STREAM_ORDER.map((stream) =>
        this.prisma.exchangeSyncRun.findFirst({
          where: {
            stream,
            status: ExchangeSyncStatus.SUCCESS,
            windowFrom: from,
            windowTo: to,
            finishedAt: { gte: since },
          },
          orderBy: { finishedAt: 'desc' },
        }),
      ),
    );
    if (recent.every((r) => r !== null)) return { runs: recent, reused: true };
    return {
      runs: await this.runAll(
        ExchangeSyncTrigger.MANUAL,
        triggeredById,
        window,
      ),
      reused: false,
    };
  }

  private lastAcceptedRefresh = 0;

  /**
   * V35: refreshes the OGX forecast: every application GIS currently shows as accepted. Each one is
   * kept on the same participant row (keyed by Application ID) that becomes the approved one, so a
   * payment or contract recorded now is already there at approval. Rows no longer accepted and
   * never approved leave the forecast; if they paid something they are flagged (a refund to look
   * at). Nothing posts. A refresh in the last [reuseWithinMs] is reused.
   */
  async refreshAccepted(
    triggeredById: string | null,
    reuseWithinMs = 0,
  ): Promise<{
    refreshedAt: Date;
    reused: boolean;
    accepted: number;
    left: number;
  }> {
    if (!this.gis) throw new Error('GIS sync is not configured');
    const now = this.clock.now();
    if (
      reuseWithinMs > 0 &&
      now.getTime() - this.lastAcceptedRefresh < reuseWithinMs
    ) {
      return {
        refreshedAt: new Date(this.lastAcceptedRefresh),
        reused: true,
        accepted: 0,
        left: 0,
      };
    }
    // 1. Fetch every page first: a failure writes nothing. V37: the current month only (Tunis
    // time), on "date marked accepted by host".
    const month = todayIn(now).slice(0, 7);
    const window = { from: firstOfMonth(now), to: addDays(todayIn(now), 1) };
    const rows = [];
    for (let page = 1, total = 1; page <= total; page++) {
      const res = await this.gis.fetchAcceptedPage(window, page);
      total = res.totalPages;
      rows.push(...res.data);
    }
    const byId = new Map<string, MappedApplication>();
    for (const row of rows) {
      const m = mapApplication(row, ExchangeDirection.OGX);
      // Only still-accepted rows (an approved one belongs to the normal sync).
      if (m && !m.dateApproved) byId.set(m.applicationId, m);
    }
    const ids = [...byId.keys()];

    // 2. Same rows as the OGX sync: never both at once.
    const result = await this.prisma.$transaction(
      async (lockTx) => {
        const locked = await lockTx.$queryRaw<{ locked: boolean }[]>`
          SELECT pg_try_advisory_xact_lock(hashtext(${'exchange-sync:OGX'})) AS locked`;
        if (!locked[0]?.locked) return null;
        const rates = await this.prisma.exchangeFeeRate.findMany();
        const accounts = await this.prisma.chartOfAccount.findMany({
          where: { name: { in: Object.values(REVENUE_ACCOUNT_BY_CATEGORY) } },
          select: { id: true, name: true },
        });
        const accountByName = new Map(accounts.map((a) => [a.name, a.id]));
        for (const m of byId.values()) {
          await this.upsert(m, rates, accountByName, now, triggeredById);
        }
        // Accepted again after leaving: back in the forecast.
        await this.prisma.exchangeParticipant.updateMany({
          where: { applicationId: { in: ids }, leftAcceptedAt: { not: null } },
          data: { leftAcceptedAt: null },
        });
        // 3. Accepted this month, no longer accepted, never approved: out of the forecast. Rows
        // of an earlier month are left as they are (the forecast shows this month only).
        const gone = (
          await this.prisma.exchangeParticipant.findMany({
            where: {
              direction: ExchangeDirection.OGX,
              dateApproved: null,
              dateAccepted: {
                gte: new Date(`${addDays(window.from, -1)}T00:00:00Z`),
              },
              leftAcceptedAt: null,
              applicationId: { notIn: ids },
            },
            include: { collection: { include: { payments: true } } },
          })
        ).filter(
          (g) =>
            g.dateAccepted && todayIn(g.dateAccepted).slice(0, 7) === month,
        );
        for (const g of gone) {
          const paid = (g.collection?.payments ?? []).some(
            (p) => !p.reversedAt,
          );
          const reasons = paid
            ? [...new Set([...g.reviewReasons, REVIEW.LEFT_ACCEPTED])]
            : g.reviewReasons;
          await this.prisma.$transaction(async (tx) => {
            await tx.exchangeParticipant.update({
              where: { id: g.id },
              data: {
                leftAcceptedAt: now,
                reviewReasons: reasons,
                needsReview: reasons.length > 0,
              },
            });
            await this.audit.record(
              {
                actorUserId: triggeredById,
                action: 'exchange_participant.left_accepted',
                entityType: 'ExchangeParticipant',
                entityId: g.id,
                before: { gisStatus: g.gisStatus },
                after: { leftAcceptedAt: now.toISOString(), paid },
                source: AuditSource.API_SYNC,
              },
              tx,
            );
          });
        }
        return gone.length;
      },
      { timeout: LOCK_TX_TIMEOUT_MS, maxWait: 10_000 },
    );
    if (result === null) {
      return { refreshedAt: now, reused: true, accepted: ids.length, left: 0 };
    }
    this.lastAcceptedRefresh = now.getTime();
    return {
      refreshedAt: now,
      reused: false,
      accepted: ids.length,
      left: result,
    };
  }

  async runStream(
    stream: ExchangeDirection,
    trigger: ExchangeSyncTrigger,
    triggeredById: string | null = null,
    fixedWindow?: SyncWindow,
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
          await this.sync(stream, run.id, triggeredById, fixedWindow);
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
    fixedWindow?: SyncWindow,
  ): Promise<void> {
    if (!this.gis) throw new Error('GIS sync is not configured');
    const now = this.clock.now();
    const state = await this.prisma.exchangeSyncState.findUnique({
      where: { stream },
    });
    const window =
      fixedWindow ??
      syncWindow(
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

    // 3b. Participants outside this window still "to be set": price them if a fee now applies
    // (e.g. the fee table gained a rate, V8). Only empty amounts are filled (A32).
    counts.updated += await this.completePending(
      stream,
      new Set(byId.keys()),
      rates,
      accountByName,
      triggeredById,
    );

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
        include: { collection: true },
      });

      if (!existing) {
        const personId = await this.personFor(tx, m, actorUserId);
        const fee = pickFeeRate(rates, m.category, m.duration, m.streamDate);
        const reasons = [...reviewReasons];
        // Already withdrawn/rejected when first seen (A30): keep it, but a human must look.
        if (isNegativeStatus(m.gisStatus))
          reasons.push(REVIEW.STATUS_REGRESSED);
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

      // Existing: refresh GIS fields and status. Payments are never touched, and a collection
      // only gets what it is still missing (A32): a value already set is never changed.
      const reasons = new Set(
        existing.reviewReasons.filter(
          (r) =>
            r !== REVIEW.UNKNOWN_PROGRAMME && r !== REVIEW.UNKNOWN_DURATION,
        ),
      );
      for (const r of reviewReasons) reasons.add(r);
      if (isStatusRegression(existing.gisStatus, m.gisStatus))
        reasons.add(REVIEW.STATUS_REGRESSED);
      // V35: approved after being accepted: the forecast flags no longer apply.
      const promoted = !!m.dateApproved && !!existing.leftAcceptedAt;
      if (m.dateApproved) reasons.delete(REVIEW.LEFT_ACCEPTED);

      const filled = existing.collection
        ? await this.fillMissingCollection(
            tx,
            existing.collection,
            m,
            rates,
            accountByName,
            actorUserId,
          )
        : { expectedAmount: false, revenueAccount: false };
      if (filled.expectedAmount) reasons.delete(REVIEW.FEE_TO_BE_SET);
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
      // needsReview always says whether a reason is left: once GIS fixes the data, the flag goes.
      const nextNeedsReview = nextReasons.length > 0;
      if (reasonsChanged || nextNeedsReview !== existing.needsReview) {
        changed.reviewReasons = nextReasons;
        changed.needsReview = nextNeedsReview;
        before.reviewReasons = existing.reviewReasons;
        before.needsReview = existing.needsReview;
      }

      const isChange =
        Object.keys(changed).length > 0 ||
        filled.expectedAmount ||
        filled.revenueAccount;
      await tx.exchangeParticipant.update({
        where: { id: existing.id },
        data: {
          ...changed,
          ...(isChange ? { raw } : {}),
          ...(promoted ? { leftAcceptedAt: null } : {}),
          lastSeenAt: now,
        },
      });
      if (!isChange)
        return { outcome: 'unchanged', needsReview: existing.needsReview };
      if (Object.keys(changed).length === 0)
        return { outcome: 'updated', needsReview: existing.needsReview };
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

  /**
   * A32: completes an amount-due record that was created while GIS data was unknown.
   * - no revenue account yet and the category is now known -> the A2 account;
   * - no amount due yet and a fee now applies -> that fee, priced like a first sync (A22).
   * Only empty values are filled, with a conditional update so a value the VP set meanwhile
   * always wins. Payments can't exist yet (they need both values), so nothing is re-priced.
   * Never posts. Audited as API_SYNC.
   */
  /**
   * A32 for participants this run did not fetch: those of [stream] whose amount due is still
   * empty although their category and duration are known. Returns how many were completed.
   */
  private async completePending(
    stream: ExchangeDirection,
    fetched: ReadonlySet<string>,
    rates: FeeRateRow[],
    accountByName: Map<string, string>,
    actorUserId: string | null,
  ): Promise<number> {
    const pending = await this.prisma.exchangeParticipant.findMany({
      where: {
        direction: stream,
        category: { not: null },
        duration: { not: null },
        collection: { expectedAmount: null },
      },
      include: { collection: true },
    });
    let completed = 0;
    for (const p of pending) {
      if (fetched.has(p.applicationId) || !p.collection) continue;
      const collection = p.collection;
      const streamDate =
        stream === ExchangeDirection.OGX ? p.dateApproved : p.dateRealized;
      const done = await this.prisma.$transaction(async (tx) => {
        const filled = await this.fillMissingCollection(
          tx,
          collection,
          { category: p.category, duration: p.duration, streamDate },
          rates,
          accountByName,
          actorUserId,
        );
        if (!filled.expectedAmount) return false;
        const reasons = p.reviewReasons.filter(
          (r) => r !== REVIEW.FEE_TO_BE_SET,
        );
        await tx.exchangeParticipant.update({
          where: { id: p.id },
          data: { reviewReasons: reasons, needsReview: reasons.length > 0 },
        });
        return true;
      });
      if (done) completed++;
    }
    return completed;
  }

  private async fillMissingCollection(
    tx: Prisma.TransactionClient,
    collection: {
      id: string;
      expectedAmount: Prisma.Decimal | null;
      revenueAccountId: string | null;
    },
    m: Pick<MappedApplication, 'category' | 'duration' | 'streamDate'>,
    rates: FeeRateRow[],
    accountByName: Map<string, string>,
    actorUserId: string | null,
  ): Promise<{ expectedAmount: boolean; revenueAccount: boolean }> {
    const result = { expectedAmount: false, revenueAccount: false };
    const after: Record<string, unknown> = {};

    const accountId =
      collection.revenueAccountId === null && m.category
        ? (accountByName.get(REVENUE_ACCOUNT_BY_CATEGORY[m.category]) ?? null)
        : null;
    if (accountId) {
      const { count } = await tx.exchangeCollection.updateMany({
        where: { id: collection.id, revenueAccountId: null },
        data: { revenueAccountId: accountId },
      });
      if (count === 1) {
        result.revenueAccount = true;
        after.revenueAccountId = accountId;
      }
    }

    const fee =
      collection.expectedAmount === null
        ? pickFeeRate(rates, m.category, m.duration, m.streamDate)
        : null;
    if (fee) {
      const { count } = await tx.exchangeCollection.updateMany({
        where: { id: collection.id, expectedAmount: null },
        data: { expectedAmount: fee.amount, feeRateId: fee.id },
      });
      if (count === 1) {
        result.expectedAmount = true;
        after.expectedAmount = fee.amount.toFixed(3);
        after.feeRateId = fee.id;
      }
    }

    if (result.expectedAmount || result.revenueAccount)
      await this.audit.record(
        {
          actorUserId,
          action: 'exchange_collection.completed_by_sync',
          entityType: 'ExchangeCollection',
          entityId: collection.id,
          before: {
            expectedAmount: collection.expectedAmount?.toFixed(3) ?? null,
            revenueAccountId: collection.revenueAccountId,
          },
          after: redact(after),
          source: AuditSource.API_SYNC,
        },
        tx,
      );
    return result;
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
