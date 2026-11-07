import { ExchangeCategory } from '@prisma/client';

/**
 * A2: a participant payment is income on that product's fee account —
 * "Partner Fee" for incoming products, "Program Fee" for outgoing products.
 * Names are the Chart of Accounts names (chart-of-accounts.data.ts).
 */
export const REVENUE_ACCOUNT_BY_CATEGORY: Record<ExchangeCategory, string> = {
  IGTA: 'LC | Direct Revenue: iGTa Partner Fee',
  IGTE: 'LC | Direct Revenue: iGTe Partner Fee',
  IGV: 'LC | Direct Revenue: iGV Partner Fee',
  OGTA: 'LC | Direct Revenue: oGTa Program Fee',
  OGTE: 'LC | Direct Revenue: oGTe Program Fee',
  OGV: 'LC | Direct Revenue: oGV Program Fee',
};
