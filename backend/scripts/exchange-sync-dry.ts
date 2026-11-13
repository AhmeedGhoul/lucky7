/**
 * GIS sync DRY RUN: calls the real GIS API for a date range and writes NOTHING.
 *
 *   npm run exchange:sync:dry                                  # current month (Africa/Tunis)
 *   npm run exchange:sync:dry -- --from 2026-01-01 --to 2026-12-31
 *
 * Prints counts only: per stream, per category and duration, how many would be new vs
 * already known (a read-only lookup by Application ID), and current month vs whole year
 * totals so you can check that the date filter really applies.
 * It never prints names, IDs or the token.
 */
import { ExchangeDirection, PrismaClient } from '@prisma/client';
import { addDays, isValidDateOnly, todayIn } from '../src/common/dates';
import { validateEnv } from '../src/config/env.validation';
import { GisClient } from '../src/exchange/gis.client';
import { GisApplication } from '../src/exchange/gis.types';
import {
  isNegativeStatus,
  mapApplication,
  MappedApplication,
} from '../src/exchange/map-application';
import { redactSecret } from '../src/exchange/redact-secret';
import { firstOfMonth, SyncWindow } from '../src/exchange/window';

const STREAMS: ExchangeDirection[] = ['OGX', 'ICX'];

function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

function parseRange(now: Date): SyncWindow {
  const from = arg('from') ?? firstOfMonth(now);
  const to = arg('to') ?? addDays(todayIn(now), 1);
  for (const [k, v] of [
    ['--from', from],
    ['--to', to],
  ] as const)
    if (!isValidDateOnly(v))
      throw new Error(`${k} must be a date like 2026-11-01`);
  if (from > to) throw new Error('--from must not be after --to');
  return { from, to };
}

async function fetchAll(
  gis: GisClient,
  stream: ExchangeDirection,
  window: SyncWindow,
) {
  const rows = [];
  let pages = 0;
  for (let page = 1, total = 1; page <= total; page++) {
    const res = await gis.fetchPage(stream, window, page);
    pages++;
    total = res.totalPages;
    rows.push(...res.data);
  }
  return { rows, pages };
}

function dedupe(rows: unknown[], stream: ExchangeDirection) {
  const byId = new Map<string, MappedApplication>();
  let unreadable = 0;
  for (const row of rows) {
    const m = mapApplication(row as never, stream);
    if (m) byId.set(m.applicationId, m);
    else unreadable++;
  }
  return { mapped: [...byId.values()], unreadable };
}

async function knownIds(ids: string[]): Promise<Set<string> | null> {
  const prisma = new PrismaClient();
  try {
    // Read-only lookup. The dry run never writes.
    const rows = await prisma.exchangeParticipant.findMany({
      where: { applicationId: { in: ids } },
      select: { applicationId: true },
    });
    return new Set(rows.map((r) => r.applicationId));
  } catch {
    return null;
  } finally {
    await prisma.$disconnect();
  }
}

/** Distinct raw duration_type values (enum-like, not personal data) with counts. */
function rawDurations(rows: unknown[]): string {
  const counts = new Map<string, number>();
  for (const row of rows as GisApplication[]) {
    const t = row.opportunity?.opportunity_duration_type;
    const v = t?.duration_type;
    const key = !row.opportunity
      ? '(no opportunity)'
      : t === null || t === undefined
        ? '(no opportunity_duration_type)'
        : v === null || v === undefined
          ? '(null)'
          : typeof v === 'string' && v.trim() === ''
            ? '(empty)'
            : JSON.stringify(v);
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([k, n]) => `    ${k.padEnd(32)} ${String(n).padStart(6)}`)
    .join('\n');
}

/** current_status values (enum-like, not personal data) with counts; negative ones are flagged (A30). */
function statuses(mapped: MappedApplication[]): string {
  const counts = new Map<string, number>();
  for (const m of mapped)
    counts.set(m.gisStatus, (counts.get(m.gisStatus) ?? 0) + 1);
  return [...counts.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(
      ([k, n]) =>
        `    ${k.padEnd(22)} ${String(n).padStart(6)}${isNegativeStatus(k) ? '  (flagged STATUS_REGRESSED on first sync)' : ''}`,
    )
    .join('\n');
}

function table(mapped: MappedApplication[]): string {
  const counts = new Map<string, number>();
  for (const m of mapped) {
    const key = `${m.category ?? 'UNKNOWN'} / ${m.duration ?? 'UNKNOWN'}`;
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([k, n]) => `    ${k.padEnd(22)} ${String(n).padStart(6)}`)
    .join('\n');
}

async function main(): Promise<void> {
  try {
    process.loadEnvFile('.env');
  } catch {
    // no .env file: use the environment as is
  }
  const env = validateEnv({ ...process.env });
  if (!env.EXPA_API_URL || !env.EXPA_API_TOKEN || !env.EXPA_LC_ID)
    throw new Error('Set EXPA_API_URL, EXPA_API_TOKEN and EXPA_LC_ID in .env');
  const gis = new GisClient({
    url: env.EXPA_API_URL,
    token: env.EXPA_API_TOKEN,
    lcId: env.EXPA_LC_ID,
    timeoutMs: env.EXPA_TIMEOUT_MS,
  });

  const now = new Date();
  const range = parseRange(now);
  const month: SyncWindow = {
    from: firstOfMonth(now),
    to: addDays(todayIn(now), 1),
  };
  const year: SyncWindow = {
    from: `${todayIn(now).slice(0, 4)}-01-01`,
    to: month.to,
  };

  console.log('GIS sync DRY RUN — nothing is written to the database.');
  console.log(`Range: ${range.from} → ${range.to} (Africa/Tunis dates)\n`);

  for (const stream of STREAMS) {
    const field = stream === 'OGX' ? 'date_approved' : 'date_realized';
    const { rows, pages } = await fetchAll(gis, stream, range);
    const { mapped, unreadable } = dedupe(rows, stream);
    const outside = mapped.filter((m) => {
      const d = m.streamDate ? todayIn(m.streamDate) : null;
      return !d || d < range.from || d > range.to;
    }).length;
    const known = await knownIds(mapped.map((m) => m.applicationId));

    console.log(`== ${stream} (filtered by ${field}) ==`);
    console.log(
      `  pages: ${pages}, rows: ${rows.length}, unique applications: ${mapped.length}`,
    );
    if (unreadable)
      console.log(
        `  rows without application/person id (skipped): ${unreadable}`,
      );
    console.log(
      `  flagged for review (unknown programme or duration): ${mapped.filter((m) => m.reviewReasons.length > 0).length}`,
    );
    console.log(`  ${field} outside the range (should be 0): ${outside}`);
    console.log('  raw duration_type values from GIS:');
    console.log(rawDurations(rows) || '    (none)');
    console.log('  current_status values from GIS:');
    console.log(statuses(mapped) || '    (none)');
    console.log('  by category / duration:');
    console.log(table(mapped) || '    (none)');
    if (known) {
      const already = mapped.filter((m) => known.has(m.applicationId)).length;
      console.log(
        `  would be new: ${mapped.length - already}, already known: ${already}`,
      );
    } else {
      console.log('  new vs already known: unknown (database not reachable)');
    }

    const monthCount = dedupe((await fetchAll(gis, stream, month)).rows, stream)
      .mapped.length;
    const yearCount = dedupe((await fetchAll(gis, stream, year)).rows, stream)
      .mapped.length;
    console.log(`  current month (${month.from} → ${month.to}): ${monthCount}`);
    console.log(`  whole year    (${year.from} → ${year.to}): ${yearCount}\n`);
  }
  console.log(
    `Query mode used: ${gis.mode === 'variables' ? 'GraphQL variables' : 'validated literal query (the API refused variables)'}`,
  );
}

main().catch((e: unknown) => {
  const token = process.env.EXPA_API_TOKEN;
  const message = e instanceof Error ? e.message : String(e);
  console.error(`Dry run failed: ${redactSecret(message, token)}`);
  process.exitCode = 1;
});
