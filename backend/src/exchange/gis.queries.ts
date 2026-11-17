import { ExchangeDirection } from '@prisma/client';
import { isValidDateOnly } from '../common/dates';

/**
 * The two GIS GraphQL queries (VP §4.2, §5.2), kept as constants.
 * - OGX: Bardo is the participant's home LC (person_committee), filtered by date_approved.
 *   Also asks for slot start AND end dates, which VP §4.3 lists but the §4.2 query omitted.
 * - ICX: Bardo hosts the opportunity (opportunity_home_lc), filtered by date_realized.
 * Programmes 7, 8, 9 are GV, GTa, GTe.
 */
const COMMON_FIELDS =
  'id person { full_name id home_lc { name } home_mc { name } } created_at host_lc_name current_status date_approved date_matched ' +
  'opportunity { title id opportunity_duration_type { duration_type } programme { short_name_display } }';

interface StreamSpec {
  lcFilter: string;
  dateField: string;
  extraFields: string;
}

export const STREAMS: Record<ExchangeDirection, StreamSpec> = {
  OGX: {
    lcFilter: 'person_committee',
    dateField: 'date_approved',
    extraFields: 'slot { start_date end_date }',
  },
  ICX: {
    lcFilter: 'opportunity_home_lc',
    dateField: 'date_realized',
    extraFields: 'date_realized experience_end_date slot { start_date }',
  },
};

const PROGRAMMES = '[7,8,9]';

function selection(stream: ExchangeDirection): string {
  return `{ data { ${COMMON_FIELDS} ${STREAMS[stream].extraFields} } paging { total_pages } }`;
}

/** Preferred form: a constant document; LC id, dates and page go in GraphQL variables. */
export function variablesQuery(stream: ExchangeDirection): string {
  const s = STREAMS[stream];
  return (
    `query FinBardo${stream}($lc: Int!, $from: String!, $to: String!, $page: Int!, $perPage: Int!) ` +
    `{ allOpportunityApplication(filters: { ${s.lcFilter}: $lc programmes: ${PROGRAMMES} ` +
    `${s.dateField}: { from: $from to: $to } sort: ${s.dateField} } ` +
    `pagination: { page: $page, per_page: $perPage }) ${selection(stream)} }`
  );
}

export interface QueryParams {
  lcId: number;
  from: string; // YYYY-MM-DD
  to: string; // YYYY-MM-DD
  page: number;
  perPage: number;
}

/** Throws unless every value is a safe whole number or a real YYYY-MM-DD date. */
export function assertSafeParams(p: QueryParams): void {
  for (const [name, n] of [
    ['lcId', p.lcId],
    ['page', p.page],
    ['perPage', p.perPage],
  ] as const) {
    if (!Number.isSafeInteger(n) || n < 1)
      throw new Error(`Invalid GIS query parameter: ${name}`);
  }
  for (const [name, d] of [
    ['from', p.from],
    ['to', p.to],
  ] as const) {
    if (typeof d !== 'string' || !isValidDateOnly(d))
      throw new Error(`Invalid GIS query parameter: ${name}`);
  }
}

/**
 * Fallback for when the API does not accept variables for these fields: the same query with
 * the values written in. Only values that passed assertSafeParams (digits, and dates that
 * match YYYY-MM-DD exactly) are ever inserted, so nothing else can reach the query text.
 */
export function literalQuery(
  stream: ExchangeDirection,
  p: QueryParams,
): string {
  assertSafeParams(p);
  const s = STREAMS[stream];
  return (
    `query FinBardo${stream} { allOpportunityApplication(filters: { ${s.lcFilter}: ${p.lcId} ` +
    `programmes: ${PROGRAMMES} ${s.dateField}: { from: "${p.from}" to: "${p.to}" } sort: ${s.dateField} } ` +
    `pagination: { page: ${p.page}, per_page: ${p.perPage} }) ${selection(stream)} }`
  );
}

/**
 * V35: OGX applications currently accepted in GIS (status "accepted", shown as "matched"), with no
 * date window: the whole forecast is refreshed each time (one LC: a few dozen rows).
 */
export function acceptedVariablesQuery(): string {
  const s = STREAMS.OGX;
  return (
    `query FinBardoAccepted($lc: Int!, $page: Int!, $perPage: Int!) ` +
    `{ allOpportunityApplication(filters: { ${s.lcFilter}: $lc programmes: ${PROGRAMMES} ` +
    `statuses: ["accepted"] } pagination: { page: $page, per_page: $perPage }) ${selection('OGX')} }`
  );
}

export function acceptedLiteralQuery(
  p: Pick<QueryParams, 'lcId' | 'page' | 'perPage'>,
): string {
  for (const n of [p.lcId, p.page, p.perPage]) {
    if (!Number.isSafeInteger(n) || n < 1)
      throw new Error('Invalid GIS query parameter');
  }
  const s = STREAMS.OGX;
  return (
    `query FinBardoAccepted { allOpportunityApplication(filters: { ${s.lcFilter}: ${p.lcId} ` +
    `programmes: ${PROGRAMMES} statuses: ["accepted"] } ` +
    `pagination: { page: ${p.page}, per_page: ${p.perPage} }) ${selection('OGX')} }`
  );
}
