import { AccountClassification as C } from '@prisma/client';

/**
 * Spec Appendix A — the 97 Chart of Accounts entries, names copied verbatim
 * (including the spec's spelling, e.g. "Inititives").
 */
export const APPENDIX_A_ACCOUNTS: ReadonlyArray<[name: string, c: C]> = [
  ['LC | Direct Revenue: iGV Partner Fee', C.REVENUE],
  ['LC | Direct Revenue: iGV Accommodation Fee', C.REVENUE],
  [
    'LC | Direct Revenue: iGV Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: iGV Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | Direct Revenue: iGV Other', C.REVENUE],
  ['LC | Direct Revenue: oGV Program Fee', C.REVENUE],
  [
    'LC | Direct Revenue: oGV Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: oGV Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | Direct Revenue: iGTa Partner Fee', C.REVENUE],
  [
    'LC | Direct Revenue: iGTa Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: iGTa Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | Direct Revenue: iGTa Other', C.REVENUE],
  ['LC | Direct Revenue: oGTa Program Fee', C.REVENUE],
  [
    'LC | Direct Revenue: oGTa Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: oGTa Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | Direct Revenue: iGTe Partner Fee', C.REVENUE],
  [
    'LC | Direct Revenue: iGTe Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: iGTe Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | Direct Revenue: iGTe Other', C.REVENUE],
  ['LC | Direct Revenue: oGTe Program Fee', C.REVENUE],
  [
    'LC | Direct Revenue: oGTe Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | Direct Revenue: oGTe Discounts (contra account)', C.CONTRA_REVENUE],
  ['LC | EwA Revenue: YouthSpeak Partner Fee', C.REVENUE],
  ['LC | EwA Revenue: YouthSpeak Participant Fee', C.REVENUE],
  ['LC | EwA Revenue: YouthSpeak Others', C.REVENUE],
  ['LC | EwA Revenue: Heading the Future Participant Fee', C.REVENUE],
  ['LC | EwA Revenue: Heading the Future Partner Fee', C.REVENUE],
  [
    'LC | EwA Revenue: Heading the Future Refunds & Returns (contra account)',
    C.CONTRA_REVENUE,
  ],
  [
    'LC | EwA Revenue: Heading the Future Discounts (contra account)',
    C.CONTRA_REVENUE,
  ],
  ['LC | EwA Revenue: Heading the Future Others', C.REVENUE],
  ['LC | EwA Revenues: Entity EwA Inititives Participant Fee', C.REVENUE],
  ['LC | EwA Revenues: Entity EwA Inititives Partner Fee', C.REVENUE],
  ['LC | EwA Revenues: Local Volunteer', C.REVENUE],
  [
    'LC | Project Mgt Revenue: Conference and Meetings (National+Local) Participant Fee',
    C.REVENUE,
  ],
  [
    'LC | Project Mgt Revenue: Conference and Meetings (National+Local) Partner Fee',
    C.REVENUE,
  ],
  [
    'LC | Project Mgt Revenue: Conference and Meetings (International) Participant Fee',
    C.REVENUE,
  ],
  [
    'LC | Project Mgt Revenue: Conference and Meetings (International) Partner Fee',
    C.REVENUE,
  ],
  ['LC | Project Mgt Revenue: Digital Engagement Participant Fee', C.REVENUE],
  ['LC | Project Mgt Revenue: Digital Engagement Partner Fee', C.REVENUE],
  [
    'LC | Project Mgt Revenue: Other Portfolio & Initiatives Partner Fee',
    C.REVENUE,
  ],
  [
    'LC | Project Mgt Revenue: Other Portfolio & Initiatives Participant Fee',
    C.REVENUE,
  ],
  ['LC | Project Mgt Revenue: Grants, Donations, Subsidies', C.REVENUE],
  ['LC | Miscellaneous Revenue', C.REVENUE],
  ['LC | Direct Costs: iGV Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: iGV Accommodation', C.DIRECT_COST],
  ['LC | Direct Costs: iGV Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: iGV Other', C.DIRECT_COST],
  ['LC | Direct Costs: oGV Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: oGV Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: oGV Other', C.DIRECT_COST],
  ['LC | Direct Costs: iGTa Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: iGTa Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: iGTa Other', C.DIRECT_COST],
  ['LC | Direct Costs: oGTa Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: oGTa Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: oGTa Other', C.DIRECT_COST],
  ['LC | Direct Costs: iGTe Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: iGTe Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: iGTe Other', C.DIRECT_COST],
  ['LC | Direct Costs: oGTe Marketing', C.DIRECT_COST],
  ['LC | Direct Costs: oGTe Quality Cases', C.DIRECT_COST],
  ['LC | Direct Costs: oGTe Other', C.DIRECT_COST],
  ['LC | EwA Costs: YouthSpeak', C.DIRECT_COST],
  ['LC | EwA Costs: YouthSpeak Marketing', C.DIRECT_COST],
  ['LC | EwA Cost: Heading for the Future', C.DIRECT_COST],
  ['LC | EwA Cost: Heading for the Future Marketing', C.DIRECT_COST],
  ['LC | EwA Cost: Entity EwA Inititives', C.DIRECT_COST],
  ['LC | EwA Costs: Local Volunteer', C.DIRECT_COST],
  [
    'LC | Project Mgt Costs: Conference and Meetings (National+Local)',
    C.DIRECT_COST,
  ],
  [
    'LC | Project Mgt Costs: Conference and Meetings (International)',
    C.DIRECT_COST,
  ],
  ['LC | Project Mgt Costs: Digital Engagement', C.DIRECT_COST],
  ['LC | Project Mgt Costs: Other Portfolio & Inititives', C.DIRECT_COST],
  ['LC | Project Mgt Costs: Partnership Logistics', C.DIRECT_COST],
  ['LC | Bank Fees', C.EXPENSE],
  ['LC | Taxes', C.EXPENSE],
  ['LC | Overhead Costs: (Office)', C.OVERHEAD],
  ['LC | Overhead Costs: (HR)', C.OVERHEAD],
  ['LC | Overhead Costs: (Legality)', C.OVERHEAD],
  ['LC | Overhead Costs: (Planning & LnD)', C.OVERHEAD],
  ['LC | Overhead Costs: Other Marketing', C.OVERHEAD],
  ['LC | Overhead Costs: PR & Branding Costs', C.OVERHEAD],
  ['LC | Overhead Costs: (National Conf. Travelling)', C.OVERHEAD],
  ['LC | Overhead Costs: (International Conf. Travelling + Visa)', C.OVERHEAD],
  ['LC | Entity Affiliation Fee Costs: iGV Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: oGV Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: iGTa Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: oGTa Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: iGTe Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: oGTe Royalty', C.AFFILIATION_FEE],
  ['LC | Entity Affiliation Fee Costs: Fixed Payment', C.AFFILIATION_FEE],
  [
    'LC | Entity Affiliation Fee Costs: Other Variable Payment',
    C.AFFILIATION_FEE,
  ],
  ['LC | Uncollectible Accounts Costs', C.EXPENSE],
  ['LC | Miscellaneous Costs', C.EXPENSE],
  ['LC | Bank Account 1', C.ASSET_CASH],
  ['LC | Bank Account 2', C.ASSET_CASH],
  ['LC | Petty Cash', C.ASSET_CASH],
  ['LC | Cash Shortage / Theft', C.LOSS],
];

/** Appendix A accounts the code looks up by a stable key instead of by name. */
export const SYSTEM_KEYS_BY_NAME: Readonly<Record<string, string>> = {
  'LC | Bank Account 1': 'BANK_1',
  'LC | Bank Account 2': 'BANK_2',
  'LC | Petty Cash': 'PETTY_CASH',
  'LC | Cash Shortage / Theft': 'CASH_SHORTAGE',
};

/** Internal control accounts implied by the spec (not in Appendix A). */
export const CONTROL_ACCOUNTS: ReadonlyArray<{
  systemKey: string;
  name: string;
  normalBalance: 'DEBIT' | 'CREDIT';
  requiresPerson: boolean;
}> = [
  {
    systemKey: 'MEMBER_HELD_FUNDS',
    name: 'Internal | Member-held LC funds',
    normalBalance: 'DEBIT',
    requiresPerson: true,
  },
  {
    systemKey: 'OWED_TO_MEMBERS',
    name: 'Internal | Owed to members',
    normalBalance: 'CREDIT',
    requiresPerson: true,
  },
  {
    systemKey: 'MEMBER_ADVANCES',
    name: 'Internal | Member advances',
    normalBalance: 'DEBIT',
    requiresPerson: true,
  },
  {
    systemKey: 'EXCHANGE_RECEIVABLES',
    name: 'Internal | Exchange receivables',
    normalBalance: 'DEBIT',
    requiresPerson: true,
  },
  {
    systemKey: 'NC_PAYABLE',
    name: 'Internal | National Committee payable',
    normalBalance: 'CREDIT',
    requiresPerson: false,
  },
  {
    systemKey: 'OPENING_BALANCE_EQUITY',
    name: 'Internal | Opening balance equity',
    normalBalance: 'CREDIT',
    requiresPerson: false,
  },
  {
    // Money the LC borrowed and must repay, per lender (spec §6.2 "loan").
    systemKey: 'LOANS_PAYABLE',
    name: 'Internal | Loans payable',
    normalBalance: 'CREDIT',
    requiresPerson: true,
  },
  {
    // Unexplained treasury differences not tied to a recorded transaction, until cleared.
    systemKey: 'TREASURY_CORRECTIONS',
    name: 'Internal | Treasury corrections (suspense)',
    normalBalance: 'CREDIT',
    requiresPerson: false,
  },
];

/**
 * Group names in the spec are not spelled consistently ("EwA Revenue" vs "EwA Revenues",
 * "EwA Costs" vs "EwA Cost"). Account names stay verbatim; only the parent group is normalized.
 */
export const GROUP_ALIASES: Readonly<Record<string, string>> = {
  'LC | EwA Revenues': 'LC | EwA Revenue',
  'LC | EwA Cost': 'LC | EwA Costs',
};
