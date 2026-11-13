import { JournalSourceType, Prisma } from '@prisma/client';

/** A journal entry's source, as ledger views return it. */
export interface EntrySource {
  sourceType: JournalSourceType;
  sourceId: string;
}

/**
 * For ledger views (P&L drill-down, treasury history): the exchange participant behind each
 * EXCHANGE_PAYMENT entry, by payment id. The app needs the participant to open the record:
 * an exchange payment has no screen of its own (VP §10: Operations is linked to the P&L).
 * One query per page of lines; other source types are ignored.
 */
export async function exchangeParticipantIds(
  db: Prisma.TransactionClient,
  sources: readonly EntrySource[],
): Promise<Map<string, string>> {
  const ids = [
    ...new Set(
      sources
        .filter((s) => s.sourceType === JournalSourceType.EXCHANGE_PAYMENT)
        .map((s) => s.sourceId),
    ),
  ];
  if (ids.length === 0) return new Map();
  const rows = await db.exchangePayment.findMany({
    where: { id: { in: ids } },
    select: { id: true, collection: { select: { participantId: true } } },
  });
  return new Map(rows.map((r) => [r.id, r.collection.participantId]));
}

/** The participant id for one source, or null when it is not an exchange payment. */
export function participantIdOf(
  links: ReadonlyMap<string, string>,
  source: EntrySource,
): string | null {
  return source.sourceType === JournalSourceType.EXCHANGE_PAYMENT
    ? (links.get(source.sourceId) ?? null)
    : null;
}
