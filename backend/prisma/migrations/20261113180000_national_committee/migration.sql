-- Spec §8: National Committee payables (never post) and payments (post once, reversible).
ALTER TYPE "ApprovalKind" ADD VALUE 'NC_PAYMENT';
ALTER TYPE "ApprovalKind" ADD VALUE 'NC_PAYMENT_REVERSE';

CREATE TYPE "NcComponent" AS ENUM ('FIXED', 'OGV', 'OGTA', 'OGTE', 'IGV', 'IGTA', 'IGTE');

CREATE TABLE "nc_payables" (
    "id" UUID NOT NULL,
    "month" DATE NOT NULL,
    "dueDate" DATE NOT NULL,
    "total" DECIMAL(14,3) NOT NULL,
    "calculatedAt" TIMESTAMP(3) NOT NULL,
    "calculatedById" UUID,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "nc_payables_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "nc_payables_month_key" ON "nc_payables"("month");
ALTER TABLE "nc_payables" ADD CONSTRAINT "nc_payables_calculatedById_fkey" FOREIGN KEY ("calculatedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
-- One row per calendar month, never a negative amount, paid on or after the month starts.
ALTER TABLE "nc_payables" ADD CONSTRAINT "nc_payables_month_first_day" CHECK (EXTRACT(DAY FROM "month") = 1);
ALTER TABLE "nc_payables" ADD CONSTRAINT "nc_payables_total_non_negative" CHECK ("total" >= 0);
ALTER TABLE "nc_payables" ADD CONSTRAINT "nc_payables_due_after_month" CHECK ("dueDate" >= "month");

CREATE TABLE "nc_payable_lines" (
    "id" UUID NOT NULL,
    "payableId" UUID NOT NULL,
    "component" "NcComponent" NOT NULL,
    "duration" "ExchangeDuration",
    "count" INTEGER NOT NULL,
    "rate" DECIMAL(14,3) NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "accountId" UUID NOT NULL,
    CONSTRAINT "nc_payable_lines_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "nc_payable_lines_payableId_idx" ON "nc_payable_lines"("payableId");
ALTER TABLE "nc_payable_lines" ADD CONSTRAINT "nc_payable_lines_payableId_fkey" FOREIGN KEY ("payableId") REFERENCES "nc_payables"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "nc_payable_lines" ADD CONSTRAINT "nc_payable_lines_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "nc_payable_lines" ADD CONSTRAINT "nc_payable_lines_count_non_negative" CHECK ("count" >= 0 AND "rate" >= 0 AND "amount" = "count" * "rate");
-- A component appears once per payable (once per duration for oGTa / oGTe).
-- (Two partial indexes: an enum-to-text cast is not IMMUTABLE, so it can't be used in an index expression.)
CREATE UNIQUE INDEX "nc_payable_lines_one_component_dur" ON "nc_payable_lines"("payableId", "component", "duration") WHERE "duration" IS NOT NULL;
CREATE UNIQUE INDEX "nc_payable_lines_one_component" ON "nc_payable_lines"("payableId", "component") WHERE "duration" IS NULL;

CREATE TABLE "nc_payments" (
    "id" UUID NOT NULL,
    "payableId" UUID NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "date" DATE NOT NULL,
    "location" "PaymentSource" NOT NULL,
    "description" TEXT,
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "reversedAt" TIMESTAMP(3),
    "reversedById" UUID,
    "reversalReason" TEXT,
    CONSTRAINT "nc_payments_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "nc_payments_payableId_idx" ON "nc_payments"("payableId");
CREATE INDEX "nc_payments_date_idx" ON "nc_payments"("date");
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_payableId_fkey" FOREIGN KEY ("payableId") REFERENCES "nc_payables"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_reversedById_fkey" FOREIGN KEY ("reversedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_amount_positive" CHECK ("amount" > 0);
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_treasury_location" CHECK ("location" IN ('BANK_1', 'BANK_2', 'PETTY_CASH'));
ALTER TABLE "nc_payments" ADD CONSTRAINT "nc_payments_reversal_complete" CHECK (("reversedAt" IS NULL) = ("reversalReason" IS NULL));
