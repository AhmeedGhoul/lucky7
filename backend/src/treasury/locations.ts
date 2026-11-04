/** The three LC money locations (spec §6). Their keys are also the accounts' systemKeys. */
export const LOCATIONS = ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const;
export type TreasuryLocation = (typeof LOCATIONS)[number];

export const LOCATION_LABELS: Readonly<Record<TreasuryLocation, string>> = {
  BANK_1: 'Bank Account 1',
  BANK_2: 'Bank Account 2',
  PETTY_CASH: 'Petty Cash',
};

export function isLocation(value: unknown): value is TreasuryLocation {
  return (
    typeof value === 'string' &&
    (LOCATIONS as readonly string[]).includes(value)
  );
}
