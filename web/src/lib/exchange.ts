// Exchange (Operations) shapes, as GET /exchange/* sends them.
export type Direction = 'OGX' | 'ICX';
export type Category = 'OGTA' | 'OGTE' | 'OGV' | 'IGTA' | 'IGTE' | 'IGV';
export type PayStatus = 'UNPAID' | 'PARTIAL' | 'PAID' | 'TO_BE_SET' | 'REAPPROVED';

export const CATEGORY_LABEL: Record<Category, string> = {
  OGTA: 'oGTa',
  OGTE: 'oGTe',
  OGV: 'oGV',
  IGTA: 'iGTa',
  IGTE: 'iGTe',
  IGV: 'iGV',
};
export const DURATION_LABEL = { SHORT: 'Short', MID: 'Mid', LONG: 'Long' } as const;

export const STAGE_LABEL: Record<string, string> = {
  matched: 'Accepted by host',
  accepted: 'EP accepted the offer',
  approved_ep_manager: 'Accepted by home',
};

export interface ParticipantItem {
  id: string;
  applicationId: string;
  fullName: string;
  direction: Direction;
  category: Category | null;
  duration: keyof typeof DURATION_LABEL | null;
  gisStatus: string;
  gisStage?: string | null;
  dateApproved: string | null;
  dateRealized: string | null;
  dateAccepted: string | null;
  leftAcceptedAt: string | null;
  accepted: boolean;
  needsReview: boolean;
  reviewReasons: string[];
  personId: string | null;
  reapproved: boolean;
  reportedToNc: boolean;
  expected: string | null;
  paid: string;
  outstanding: string | null;
  status: PayStatus;
}

export interface ExchangePayment {
  id: string;
  amount: string;
  date: string;
  method: 'BANK_1' | 'BANK_2' | 'CASH';
  collectedByMember: { id: string; fullName: string } | null;
  description: string | null;
  responsibleUserId: string;
  journalEntryId: string | null;
  reversedAt: string | null;
  reversalReason: string | null;
  attachmentCount: number;
  hasProof: boolean;
}

export interface ParticipantDetail extends ParticipantItem {
  gisPersonId: string;
  programme: string | null;
  homeLc: string | null;
  homeMc: string | null;
  hostLc: string | null;
  opportunityId: string | null;
  opportunityTitle: string | null;
  slotStart: string | null;
  slotEnd: string | null;
  experienceEnd: string | null;
  firstSeenAt: string;
  lastSeenAt: string;
  collection: null | {
    id: string;
    contractSigned: boolean | null;
    contractHolder: { id: string; fullName: string } | null;
    reapprovedAt: string | null;
    reapprovedBy: { id: string; fullName: string } | null;
    reportedToNcAt: string | null;
    revenueAccount: { id: string; name: string } | null;
    payments: ExchangePayment[];
  };
}

export const REVIEW_LABEL: Record<string, string> = {
  UNKNOWN_PROGRAMME: 'GIS sent an unknown programme.',
  UNKNOWN_DURATION: 'GIS sent an unknown duration.',
  STATUS_REGRESSED: 'GIS status went backwards (withdrawn, rejected, broken…).',
  FEE_TO_BE_SET: 'No fee rate matches: set the amount due.',
  LEFT_ACCEPTED: 'Paid while accepted, then left GIS’s accepted list without being approved: a refund to look at.',
};

export const PAY_STATUS_LABEL: Record<PayStatus, string> = {
  UNPAID: 'Unpaid',
  PARTIAL: 'Partly paid',
  PAID: 'Paid',
  TO_BE_SET: 'To be set',
  REAPPROVED: 'Re-approved',
};
