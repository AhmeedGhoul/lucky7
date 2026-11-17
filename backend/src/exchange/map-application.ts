import {
  ExchangeCategory,
  ExchangeDirection,
  ExchangeDuration,
  ExchangeProgramme,
} from '@prisma/client';
import { GisApplication } from './gis.types';

/** Why a participant needs a human look. Stored in ExchangeParticipant.reviewReasons. */
export const REVIEW = {
  UNKNOWN_PROGRAMME: 'UNKNOWN_PROGRAMME',
  UNKNOWN_DURATION: 'UNKNOWN_DURATION',
  STATUS_REGRESSED: 'STATUS_REGRESSED',
  FEE_TO_BE_SET: 'FEE_TO_BE_SET',
  /** V35: accepted, paid something, then left GIS's accepted list without being approved. */
  LEFT_ACCEPTED: 'LEFT_ACCEPTED',
} as const;
export type ReviewReason = (typeof REVIEW)[keyof typeof REVIEW];

/** GIS programme short name (VP §6) -> programme. Compared case-insensitively. */
const PROGRAMMES: Record<string, ExchangeProgramme> = {
  gta: ExchangeProgramme.GTA,
  gte: ExchangeProgramme.GTE,
  gv: ExchangeProgramme.GV,
};

/** GIS duration_type (VP §6) -> duration. Used as given, never computed from dates. */
const DURATIONS: Record<string, ExchangeDuration> = {
  short: ExchangeDuration.SHORT,
  mid: ExchangeDuration.MID,
  // What the real API sends (dry run 2026-11-08): "medium", not "mid" as VP §6 says.
  medium: ExchangeDuration.MID,
  long: ExchangeDuration.LONG,
};

const CATEGORIES: Record<
  ExchangeDirection,
  Record<ExchangeProgramme, ExchangeCategory>
> = {
  OGX: { GTA: 'OGTA', GTE: 'OGTE', GV: 'OGV' },
  ICX: { GTA: 'IGTA', GTE: 'IGTE', GV: 'IGV' },
};

export function categoryOf(
  direction: ExchangeDirection,
  programme: ExchangeProgramme,
): ExchangeCategory {
  return CATEGORIES[direction][programme];
}

export function parseProgramme(value: unknown): ExchangeProgramme | null {
  return typeof value === 'string'
    ? (PROGRAMMES[value.trim().toLowerCase()] ?? null)
    : null;
}

export function parseDuration(value: unknown): ExchangeDuration | null {
  return typeof value === 'string'
    ? (DURATIONS[value.trim().toLowerCase()] ?? null)
    : null;
}

/**
 * Progress of an application. A lower rank than before (or a negative status such as
 * "withdrawn" after "approved") is a regression: the participant is kept, flagged for review,
 * and its amount due and payments are untouched (assumption recorded in decisions.md).
 */
const STATUS_RANK: Record<string, number> = {
  open: 0,
  applied: 1,
  accepted: 2,
  matched: 2, // V35: how GIS shows an accepted application
  approved_ep_manager: 2, // V37: GT accepted by home, not yet approved
  approved: 3,
  realized: 4,
  finished: 5,
  completed: 6,
  withdrawn: -1,
  rejected: -1,
  declined: -1,
  approval_broken: -1,
  realization_broken: -1,
  break_approved: -1,
  break_realized: -1,
};

/**
 * A status that means the exchange went backwards (withdrawn, rejected, broken...). OGX rows are
 * fetched because they were approved and ICX rows because they were realized, so seeing one of
 * these on the first sync is also a regression (A30): flag it, never guess the amount due away.
 */
export function isNegativeStatus(status: string): boolean {
  return STATUS_RANK[status.trim().toLowerCase()] === -1;
}

export function isStatusRegression(previous: string, next: string): boolean {
  const before = STATUS_RANK[previous.trim().toLowerCase()];
  const after = STATUS_RANK[next.trim().toLowerCase()];
  if (before === undefined || after === undefined) return false;
  return after < before;
}

function text(value: unknown): string | null {
  if (typeof value === 'number') return String(value);
  if (typeof value !== 'string') return null;
  const t = value.trim();
  return t.length > 0 ? t : null;
}

/** An ISO timestamp from GIS -> Date, or null if missing or unreadable. */
export function parseTimestamp(value: unknown): Date | null {
  if (typeof value !== 'string' || value.trim() === '') return null;
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? null : d;
}

/** A GIS date ("2026-04-01" or a full timestamp) -> date-only (UTC midnight), or null. */
export function parseDateOnlyLoose(value: unknown): Date | null {
  if (typeof value !== 'string') return null;
  const m = /^(\d{4}-\d{2}-\d{2})/.exec(value.trim());
  if (!m) return null;
  const d = new Date(`${m[1]}T00:00:00.000Z`);
  return Number.isNaN(d.getTime()) ? null : d;
}

export interface MappedApplication {
  applicationId: string;
  gisPersonId: string;
  fullName: string;
  direction: ExchangeDirection;
  programme: ExchangeProgramme | null;
  category: ExchangeCategory | null;
  duration: ExchangeDuration | null;
  gisStatus: string;
  homeLc: string | null;
  homeMc: string | null;
  hostLc: string | null;
  opportunityId: string | null;
  opportunityTitle: string | null;
  dateApproved: Date | null;
  dateRealized: Date | null;
  /** V35: OGX acceptance date (date_matched). */
  dateAccepted: Date | null;
  /** V37: GIS's precise step (its `status`), e.g. matched / accepted / approved_ep_manager. */
  gisStage: string | null;
  gisCreatedAt: Date | null;
  slotStart: Date | null;
  slotEnd: Date | null;
  experienceEnd: Date | null;
  /** The date this stream filters on: date_approved (OGX) or date_realized (ICX). */
  streamDate: Date | null;
  reviewReasons: ReviewReason[];
  /** The GIS row as received, stored for audit/debug. */
  raw: GisApplication;
}

/**
 * One GIS row -> participant fields. Returns null when the row has no application id or
 * person id (it cannot be deduplicated or linked, so it is counted as flagged and skipped).
 */
export function mapApplication(
  row: GisApplication,
  direction: ExchangeDirection,
): MappedApplication | null {
  const applicationId = text(row.id);
  const gisPersonId = text(row.person?.id);
  if (!applicationId || !gisPersonId) return null;

  const programme = parseProgramme(
    row.opportunity?.programme?.short_name_display,
  );
  const duration = parseDuration(
    row.opportunity?.opportunity_duration_type?.duration_type,
  );
  const reviewReasons: ReviewReason[] = [];
  if (!programme) reviewReasons.push(REVIEW.UNKNOWN_PROGRAMME);
  if (!duration) reviewReasons.push(REVIEW.UNKNOWN_DURATION);

  const dateApproved = parseTimestamp(row.date_approved);
  const dateRealized = parseTimestamp(row.date_realized);
  const dateAccepted = parseTimestamp(row.date_matched);
  return {
    applicationId,
    gisPersonId,
    fullName: text(row.person?.full_name) ?? `GIS person ${gisPersonId}`,
    direction,
    programme,
    category: programme ? categoryOf(direction, programme) : null,
    duration,
    gisStatus: text(row.current_status)?.toLowerCase() ?? 'unknown',
    homeLc: text(row.person?.home_lc?.name),
    homeMc: text(row.person?.home_mc?.name),
    hostLc: text(row.host_lc_name),
    opportunityId: text(row.opportunity?.id),
    opportunityTitle: text(row.opportunity?.title),
    dateApproved,
    dateRealized,
    dateAccepted,
    gisStage: text(row.status)?.toLowerCase() ?? null,
    gisCreatedAt: parseTimestamp(row.created_at),
    slotStart: parseDateOnlyLoose(row.slot?.start_date),
    slotEnd: parseDateOnlyLoose(row.slot?.end_date),
    experienceEnd: parseDateOnlyLoose(row.experience_end_date),
    // V35: an accepted (not yet approved) OGX row is priced on its acceptance date.
    streamDate:
      direction === ExchangeDirection.OGX
        ? (dateApproved ?? dateAccepted)
        : dateRealized,
    reviewReasons,
    raw: row,
  };
}
