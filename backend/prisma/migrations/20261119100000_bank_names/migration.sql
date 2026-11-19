-- V38: the two LC banks are UIB (Bank 1) and Attijari (Bank 2). Only the names change: the accounts
-- keep their ids and system keys, so every journal line and balance stays as it is.
UPDATE "chart_of_accounts" SET "name" = 'LC | UIB' WHERE "systemKey" = 'BANK_1';
UPDATE "chart_of_accounts" SET "name" = 'LC | Attijari' WHERE "systemKey" = 'BANK_2';
