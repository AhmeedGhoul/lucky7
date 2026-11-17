/**
 * The shape of one application as the GIS (EXPA) GraphQL API returns it (VP §4.2, §5.2).
 * Every field is optional: the API is not ours, so the mapper checks everything.
 */
export interface GisApplication {
  id?: string | number | null;
  person?: {
    id?: string | number | null;
    full_name?: string | null;
    home_lc?: { name?: string | null } | null;
    home_mc?: { name?: string | null } | null;
  } | null;
  created_at?: string | null;
  host_lc_name?: string | null;
  current_status?: string | null;
  /** V37: the precise step ("matched", "accepted", "approved_ep_manager"...). */
  status?: string | null;
  date_approved?: string | null;
  /** V35: when the application was accepted ("matched" in GIS). */
  date_matched?: string | null;
  date_realized?: string | null;
  experience_end_date?: string | null;
  opportunity?: {
    id?: string | number | null;
    title?: string | null;
    opportunity_duration_type?: { duration_type?: string | null } | null;
    programme?: { short_name_display?: string | null } | null;
  } | null;
  slot?: { start_date?: string | null; end_date?: string | null } | null;
}

export interface GisPage {
  data: GisApplication[];
  totalPages: number;
}
