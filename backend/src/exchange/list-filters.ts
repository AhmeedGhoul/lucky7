import { ExchangeCategory, ExchangeDirection } from '@prisma/client';
import { todayIn } from '../common/dates';

/**
 * Operations list filters (VP decision V11, 2026-11-13). Pure functions, unit-tested.
 * - Month: a participant belongs to the Tunis calendar month of its stream date
 *   (OGX: approval date, ICX: realization date), the date it entered the list.
 * - Programme group: GV (oGV / iGV), GT (oGTa, oGTe / iGTa, iGTe), or UNKNOWN (no category yet).
 */
export const PROGRAMME_GROUPS = ['GV', 'GT', 'UNKNOWN'] as const;
export type ProgrammeGroup = (typeof PROGRAMME_GROUPS)[number];

export interface ListedParticipant {
  direction: ExchangeDirection;
  category: ExchangeCategory | null;
  dateApproved: Date | null;
  dateRealized: Date | null;
  fullName: string;
}

export function streamDateOf(p: ListedParticipant): Date | null {
  return p.direction === ExchangeDirection.OGX
    ? p.dateApproved
    : p.dateRealized;
}

/** True when the participant's stream date falls in `month` ("YYYY-MM", Tunis time). */
export function inMonth(p: ListedParticipant, month: string): boolean {
  const d = streamDateOf(p);
  return d !== null && todayIn(d).slice(0, 7) === month;
}

/** V41: True when the stream date falls between [from] and [to] (inclusive "YYYY-MM-DD", Tunis). */
export function inDateRange(
  p: ListedParticipant,
  from?: string,
  to?: string,
): boolean {
  if (!from && !to) return true;
  const d = streamDateOf(p);
  if (d === null) return false;
  const day = todayIn(d);
  return (!from || day >= from) && (!to || day <= to);
}

export function programmeGroupOf(
  category: ExchangeCategory | null,
): ProgrammeGroup {
  if (category === null) return 'UNKNOWN';
  return category === 'OGV' || category === 'IGV' ? 'GV' : 'GT';
}

/** List order: oGV, oGTa, oGTe (then iGV, iGTa, iGTe), unknown last; newest first; then name. */
const CATEGORY_ORDER: readonly ExchangeCategory[] = [
  'OGV',
  'OGTA',
  'OGTE',
  'IGV',
  'IGTA',
  'IGTE',
];

export function compareParticipants(
  a: ListedParticipant,
  b: ListedParticipant,
): number {
  const rank = (c: ExchangeCategory | null) =>
    c === null ? CATEGORY_ORDER.length : CATEGORY_ORDER.indexOf(c);
  const byCategory = rank(a.category) - rank(b.category);
  if (byCategory !== 0) return byCategory;
  const da = streamDateOf(a)?.getTime() ?? 0;
  const db = streamDateOf(b)?.getTime() ?? 0;
  if (da !== db) return db - da;
  return a.fullName.localeCompare(b.fullName);
}

/** How many participants per programme group (for the GV / GT tabs). */
export function programmeCounts(
  rows: readonly ListedParticipant[],
): Record<ProgrammeGroup, number> {
  const counts: Record<ProgrammeGroup, number> = { GV: 0, GT: 0, UNKNOWN: 0 };
  for (const r of rows) counts[programmeGroupOf(r.category)]++;
  return counts;
}
