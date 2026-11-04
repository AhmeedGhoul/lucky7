-- CreateEnum
CREATE TYPE "Role" AS ENUM ('VP_FINANCE', 'FINANCE_MANAGER');

-- CreateEnum
CREATE TYPE "PersonType" AS ENUM ('LC_MEMBER', 'OTHER');

-- CreateEnum
CREATE TYPE "AccountClassification" AS ENUM ('REVENUE', 'CONTRA_REVENUE', 'DIRECT_COST', 'EXPENSE', 'OVERHEAD', 'AFFILIATION_FEE', 'LOSS', 'ASSET_CASH', 'CONTROL');

-- CreateEnum
CREATE TYPE "NormalBalance" AS ENUM ('DEBIT', 'CREDIT');

-- CreateEnum
CREATE TYPE "TransactionType" AS ENUM ('INCOME', 'EXPENSE');

-- CreateEnum
CREATE TYPE "TransactionStatus" AS ENUM ('DRAFT', 'PENDING', 'DONE', 'VOIDED');

-- CreateEnum
CREATE TYPE "PaymentSource" AS ENUM ('BANK_1', 'BANK_2', 'PETTY_CASH', 'PERSONAL_FUNDS', 'MEMBER_HELD', 'MEMBER_ADVANCE');

-- CreateEnum
CREATE TYPE "MovementType" AS ENUM ('TRANSFER', 'MEMBER_HANDOVER', 'MEMBER_REIMBURSEMENT', 'ADVANCE_TO_MEMBER', 'ADVANCE_RETURN');

-- CreateEnum
CREATE TYPE "JournalSourceType" AS ENUM ('OPENING_BALANCE', 'FINANCIAL_EVENT', 'PAYMENT_MOVEMENT', 'RECONCILIATION', 'EXCHANGE_PAYMENT', 'NC_PAYMENT');

-- CreateEnum
CREATE TYPE "ReconciliationStatus" AS ENUM ('UNDER_INVESTIGATION', 'CONFIRMED_SHORTAGE', 'RESOLVED_NO_LOSS');

-- CreateEnum
CREATE TYPE "AuditSource" AS ENUM ('APP', 'API_SYNC', 'SYSTEM');

-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL,
    "email" TEXT NOT NULL,
    "passwordHash" TEXT NOT NULL,
    "fullName" TEXT NOT NULL,
    "role" "Role" NOT NULL,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "personId" UUID,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "persons" (
    "id" UUID NOT NULL,
    "type" "PersonType" NOT NULL,
    "fullName" TEXT NOT NULL,
    "email" TEXT,
    "phone" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "persons_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "chart_of_accounts" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "systemKey" TEXT,
    "classification" "AccountClassification" NOT NULL,
    "normalBalance" "NormalBalance" NOT NULL,
    "parentId" UUID,
    "isPostable" BOOLEAN NOT NULL DEFAULT true,
    "isBudgetable" BOOLEAN NOT NULL DEFAULT false,
    "requiresPerson" BOOLEAN NOT NULL DEFAULT false,
    "isSystem" BOOLEAN NOT NULL DEFAULT false,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "sortOrder" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "chart_of_accounts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "financial_events" (
    "id" UUID NOT NULL,
    "type" "TransactionType" NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "date" DATE NOT NULL,
    "accountId" UUID NOT NULL,
    "description" TEXT,
    "paymentSource" "PaymentSource",
    "counterpartyId" UUID,
    "memberId" UUID,
    "responsibleUserId" UUID NOT NULL,
    "status" "TransactionStatus" NOT NULL DEFAULT 'DRAFT',
    "correctsEventId" UUID,
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "financial_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "payment_movements" (
    "id" UUID NOT NULL,
    "type" "MovementType" NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "date" DATE NOT NULL,
    "fromAccountId" UUID,
    "toAccountId" UUID,
    "personId" UUID,
    "linkedEventId" UUID,
    "description" TEXT,
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "payment_movements_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "reconciliations" (
    "id" UUID NOT NULL,
    "cashAccountId" UUID NOT NULL,
    "date" DATE NOT NULL,
    "expectedBalance" DECIMAL(14,3) NOT NULL,
    "countedBalance" DECIMAL(14,3) NOT NULL,
    "difference" DECIMAL(14,3) NOT NULL,
    "explanation" TEXT,
    "status" "ReconciliationStatus" NOT NULL DEFAULT 'UNDER_INVESTIGATION',
    "resolution" TEXT,
    "reviewerId" UUID,
    "resolvedAt" TIMESTAMP(3),
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "reconciliations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "attachments" (
    "id" UUID NOT NULL,
    "storageKey" TEXT NOT NULL,
    "fileName" TEXT NOT NULL,
    "mimeType" TEXT NOT NULL,
    "sizeBytes" INTEGER NOT NULL,
    "financialEventId" UUID,
    "paymentMovementId" UUID,
    "reconciliationId" UUID,
    "uploadedById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "attachments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "journal_entries" (
    "id" UUID NOT NULL,
    "entryDate" DATE NOT NULL,
    "description" TEXT NOT NULL,
    "sourceType" "JournalSourceType" NOT NULL,
    "sourceId" UUID NOT NULL,
    "reversesEntryId" UUID,
    "reversalReason" TEXT,
    "createdById" UUID,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "journal_entries_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "journal_lines" (
    "id" UUID NOT NULL,
    "entryId" UUID NOT NULL,
    "accountId" UUID NOT NULL,
    "debit" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "credit" DECIMAL(14,3) NOT NULL DEFAULT 0,
    "personId" UUID,

    CONSTRAINT "journal_lines_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_logs" (
    "id" UUID NOT NULL,
    "actorUserId" UUID,
    "action" TEXT NOT NULL,
    "entityType" TEXT NOT NULL,
    "entityId" UUID NOT NULL,
    "before" JSONB,
    "after" JSONB,
    "source" "AuditSource" NOT NULL DEFAULT 'APP',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE UNIQUE INDEX "users_personId_key" ON "users"("personId");

-- CreateIndex
CREATE INDEX "persons_type_fullName_idx" ON "persons"("type", "fullName");

-- CreateIndex
CREATE UNIQUE INDEX "chart_of_accounts_name_key" ON "chart_of_accounts"("name");

-- CreateIndex
CREATE UNIQUE INDEX "chart_of_accounts_systemKey_key" ON "chart_of_accounts"("systemKey");

-- CreateIndex
CREATE UNIQUE INDEX "financial_events_correctsEventId_key" ON "financial_events"("correctsEventId");

-- CreateIndex
CREATE INDEX "financial_events_date_idx" ON "financial_events"("date");

-- CreateIndex
CREATE INDEX "financial_events_status_idx" ON "financial_events"("status");

-- CreateIndex
CREATE INDEX "financial_events_accountId_idx" ON "financial_events"("accountId");

-- CreateIndex
CREATE INDEX "payment_movements_date_idx" ON "payment_movements"("date");

-- CreateIndex
CREATE UNIQUE INDEX "attachments_storageKey_key" ON "attachments"("storageKey");

-- CreateIndex
CREATE UNIQUE INDEX "journal_entries_reversesEntryId_key" ON "journal_entries"("reversesEntryId");

-- CreateIndex
CREATE INDEX "journal_entries_sourceType_sourceId_idx" ON "journal_entries"("sourceType", "sourceId");

-- CreateIndex
CREATE INDEX "journal_entries_entryDate_idx" ON "journal_entries"("entryDate");

-- CreateIndex
CREATE INDEX "journal_lines_entryId_idx" ON "journal_lines"("entryId");

-- CreateIndex
CREATE INDEX "journal_lines_accountId_idx" ON "journal_lines"("accountId");

-- CreateIndex
CREATE INDEX "journal_lines_personId_accountId_idx" ON "journal_lines"("personId", "accountId");

-- CreateIndex
CREATE INDEX "audit_logs_entityType_entityId_idx" ON "audit_logs"("entityType", "entityId");

-- CreateIndex
CREATE INDEX "audit_logs_createdAt_idx" ON "audit_logs"("createdAt");

-- AddForeignKey
ALTER TABLE "users" ADD CONSTRAINT "users_personId_fkey" FOREIGN KEY ("personId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "chart_of_accounts" ADD CONSTRAINT "chart_of_accounts_parentId_fkey" FOREIGN KEY ("parentId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_counterpartyId_fkey" FOREIGN KEY ("counterpartyId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_memberId_fkey" FOREIGN KEY ("memberId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_responsibleUserId_fkey" FOREIGN KEY ("responsibleUserId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_correctsEventId_fkey" FOREIGN KEY ("correctsEventId") REFERENCES "financial_events"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_fromAccountId_fkey" FOREIGN KEY ("fromAccountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_toAccountId_fkey" FOREIGN KEY ("toAccountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_personId_fkey" FOREIGN KEY ("personId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_linkedEventId_fkey" FOREIGN KEY ("linkedEventId") REFERENCES "financial_events"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reconciliations" ADD CONSTRAINT "reconciliations_cashAccountId_fkey" FOREIGN KEY ("cashAccountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reconciliations" ADD CONSTRAINT "reconciliations_reviewerId_fkey" FOREIGN KEY ("reviewerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reconciliations" ADD CONSTRAINT "reconciliations_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_financialEventId_fkey" FOREIGN KEY ("financialEventId") REFERENCES "financial_events"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_paymentMovementId_fkey" FOREIGN KEY ("paymentMovementId") REFERENCES "payment_movements"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_reconciliationId_fkey" FOREIGN KEY ("reconciliationId") REFERENCES "reconciliations"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_uploadedById_fkey" FOREIGN KEY ("uploadedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journal_entries" ADD CONSTRAINT "journal_entries_reversesEntryId_fkey" FOREIGN KEY ("reversesEntryId") REFERENCES "journal_entries"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journal_entries" ADD CONSTRAINT "journal_entries_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journal_lines" ADD CONSTRAINT "journal_lines_entryId_fkey" FOREIGN KEY ("entryId") REFERENCES "journal_entries"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journal_lines" ADD CONSTRAINT "journal_lines_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "journal_lines" ADD CONSTRAINT "journal_lines_personId_fkey" FOREIGN KEY ("personId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_actorUserId_fkey" FOREIGN KEY ("actorUserId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- =====================================================================
-- Hand-written safety rules (Prisma cannot express these).
-- They make the database itself refuse invalid accounting data,
-- even if the application has a bug.
-- =====================================================================

-- 1. Amounts are always positive. Money never goes negative in a document;
--    direction comes from the type (income/expense, from/to).
ALTER TABLE "financial_events"  ADD CONSTRAINT "financial_events_amount_positive"  CHECK ("amount" > 0);
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_amount_positive" CHECK ("amount" > 0);

-- 2. A Done (or Voided) transaction must say where the money went/came from.
ALTER TABLE "financial_events" ADD CONSTRAINT "financial_events_done_has_payment_source"
  CHECK ("status" IN ('DRAFT', 'PENDING') OR "paymentSource" IS NOT NULL);

-- 3. Reconciliation difference is always counted − expected.
ALTER TABLE "reconciliations" ADD CONSTRAINT "reconciliations_difference_consistent"
  CHECK ("difference" = "countedBalance" - "expectedBalance");

-- 4. An attachment belongs to exactly one record.
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_exactly_one_owner"
  CHECK (num_nonnulls("financialEventId", "paymentMovementId", "reconciliationId") = 1);

-- 5. A journal line is a debit OR a credit: never both, never neither, never negative.
ALTER TABLE "journal_lines" ADD CONSTRAINT "journal_lines_one_side_positive"
  CHECK ("debit" >= 0 AND "credit" >= 0 AND (("debit" = 0) <> ("credit" = 0)));

-- 6. A reversal must give a reason, and cannot reverse itself.
ALTER TABLE "journal_entries" ADD CONSTRAINT "journal_entries_reversal_has_reason"
  CHECK ("reversesEntryId" IS NULL OR length(trim("reversalReason")) > 0);
ALTER TABLE "journal_entries" ADD CONSTRAINT "journal_entries_not_self_reversal"
  CHECK ("reversesEntryId" IS NULL OR "reversesEntryId" <> "id");

-- 7. A source document is posted at most once (reversals carry the same source, so they are excluded).
CREATE UNIQUE INDEX "journal_entries_source_posted_once"
  ON "journal_entries" ("sourceType", "sourceId")
  WHERE "reversesEntryId" IS NULL;

-- 8. Lines may only use postable, active accounts, and must name a person on person-tracked accounts.
CREATE FUNCTION finbardo_check_journal_line_account() RETURNS trigger AS $$
DECLARE
  acc RECORD;
BEGIN
  SELECT "name", "isPostable", "isActive", "requiresPerson" INTO acc
    FROM "chart_of_accounts" WHERE "id" = NEW."accountId";
  IF NOT acc."isPostable" OR NOT acc."isActive" THEN
    RAISE EXCEPTION 'Account "%" is not postable', acc."name" USING ERRCODE = 'check_violation';
  END IF;
  IF acc."requiresPerson" AND NEW."personId" IS NULL THEN
    RAISE EXCEPTION 'Account "%" requires a personId on every line', acc."name" USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER "journal_lines_check_account"
  BEFORE INSERT ON "journal_lines"
  FOR EACH ROW EXECUTE FUNCTION finbardo_check_journal_line_account();

-- 9. Every entry is balanced (sum of debits = sum of credits) and has at least 2 lines.
--    DEFERRABLE INITIALLY DEFERRED = checked at COMMIT, after all lines of the entry are inserted.
CREATE FUNCTION finbardo_check_entry_balanced() RETURNS trigger AS $$
DECLARE
  v_entry_id uuid;
  v_lines    int;
  v_debit    numeric;
  v_credit   numeric;
BEGIN
  IF TG_TABLE_NAME = 'journal_entries' THEN
    v_entry_id := NEW."id";
  ELSE
    v_entry_id := NEW."entryId";
  END IF;

  SELECT count(*), coalesce(sum("debit"), 0), coalesce(sum("credit"), 0)
    INTO v_lines, v_debit, v_credit
    FROM "journal_lines" WHERE "entryId" = v_entry_id;

  IF v_lines < 2 THEN
    RAISE EXCEPTION 'Journal entry % has % line(s); at least 2 are required', v_entry_id, v_lines
      USING ERRCODE = 'check_violation';
  END IF;
  IF v_debit <> v_credit THEN
    RAISE EXCEPTION 'Journal entry % is unbalanced: debits % <> credits %', v_entry_id, v_debit, v_credit
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER "journal_entries_balanced"
  AFTER INSERT ON "journal_entries"
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION finbardo_check_entry_balanced();

CREATE CONSTRAINT TRIGGER "journal_lines_balanced"
  AFTER INSERT ON "journal_lines"
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW EXECUTE FUNCTION finbardo_check_entry_balanced();

-- 10. Posted entries are immutable: corrections are reversal entries, never UPDATE/DELETE.
CREATE FUNCTION finbardo_forbid_ledger_change() RETURNS trigger AS $$
BEGIN
  RAISE EXCEPTION 'Ledger rows are immutable (% on %): post a reversal entry instead', TG_OP, TG_TABLE_NAME
    USING ERRCODE = 'restrict_violation';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER "journal_entries_immutable"
  BEFORE UPDATE OR DELETE ON "journal_entries"
  FOR EACH ROW EXECUTE FUNCTION finbardo_forbid_ledger_change();
CREATE TRIGGER "journal_lines_immutable"
  BEFORE UPDATE OR DELETE ON "journal_lines"
  FOR EACH ROW EXECUTE FUNCTION finbardo_forbid_ledger_change();
CREATE TRIGGER "journal_entries_no_truncate"
  BEFORE TRUNCATE ON "journal_entries"
  FOR EACH STATEMENT EXECUTE FUNCTION finbardo_forbid_ledger_change();
CREATE TRIGGER "journal_lines_no_truncate"
  BEFORE TRUNCATE ON "journal_lines"
  FOR EACH STATEMENT EXECUTE FUNCTION finbardo_forbid_ledger_change();

-- 11. The audit log is append-only too.
CREATE TRIGGER "audit_logs_immutable"
  BEFORE UPDATE OR DELETE ON "audit_logs"
  FOR EACH ROW EXECUTE FUNCTION finbardo_forbid_ledger_change();
