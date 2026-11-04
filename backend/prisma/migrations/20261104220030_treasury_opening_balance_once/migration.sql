-- Separate migration: Postgres can't use a new enum value ('OPENING_BALANCE')
-- in the same transaction that added it.

-- Each cash location has at most one active opening balance.
-- To fix a typo, reverse the opening balance first (sets "reversedAt"), then enter it again.
CREATE UNIQUE INDEX "payment_movements_opening_balance_once"
  ON "payment_movements" ("toAccountId")
  WHERE "type" = 'OPENING_BALANCE' AND "reversedAt" IS NULL;
