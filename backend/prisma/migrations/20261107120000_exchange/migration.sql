-- CreateEnum
CREATE TYPE "ExchangeDirection" AS ENUM ('OGX', 'ICX');

-- CreateEnum
CREATE TYPE "ExchangeProgramme" AS ENUM ('GTA', 'GTE', 'GV');

-- CreateEnum
CREATE TYPE "ExchangeCategory" AS ENUM ('OGTA', 'OGTE', 'OGV', 'IGTA', 'IGTE', 'IGV');

-- CreateEnum
CREATE TYPE "ExchangeDuration" AS ENUM ('SHORT', 'MID', 'LONG');

-- CreateEnum
CREATE TYPE "ExchangePaymentMethod" AS ENUM ('BANK_1', 'BANK_2', 'CASH');

-- CreateEnum
CREATE TYPE "ExchangeSyncTrigger" AS ENUM ('CRON', 'MANUAL');

-- CreateEnum
CREATE TYPE "ExchangeSyncStatus" AS ENUM ('RUNNING', 'SUCCESS', 'FAILED', 'SKIPPED_LOCKED');

-- AlterTable
ALTER TABLE "persons" ADD COLUMN     "gisPersonId" TEXT;

-- CreateTable
CREATE TABLE "exchange_participants" (
    "id" UUID NOT NULL,
    "applicationId" TEXT NOT NULL,
    "gisPersonId" TEXT NOT NULL,
    "fullName" TEXT NOT NULL,
    "direction" "ExchangeDirection" NOT NULL,
    "programme" "ExchangeProgramme",
    "category" "ExchangeCategory",
    "duration" "ExchangeDuration",
    "gisStatus" TEXT NOT NULL,
    "homeLc" TEXT,
    "homeMc" TEXT,
    "hostLc" TEXT,
    "opportunityId" TEXT,
    "opportunityTitle" TEXT,
    "dateApproved" TIMESTAMP(3),
    "dateRealized" TIMESTAMP(3),
    "gisCreatedAt" TIMESTAMP(3),
    "slotStart" DATE,
    "slotEnd" DATE,
    "experienceEnd" DATE,
    "raw" JSONB NOT NULL,
    "needsReview" BOOLEAN NOT NULL DEFAULT false,
    "reviewReasons" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "firstSeenAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "lastSeenAt" TIMESTAMP(3) NOT NULL,
    "personId" UUID,

    CONSTRAINT "exchange_participants_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "exchange_collections" (
    "id" UUID NOT NULL,
    "participantId" UUID NOT NULL,
    "expectedAmount" DECIMAL(14,3),
    "feeRateId" UUID,
    "revenueAccountId" UUID,
    "contractSigned" BOOLEAN,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "exchange_collections_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "exchange_payments" (
    "id" UUID NOT NULL,
    "collectionId" UUID NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "date" DATE NOT NULL,
    "method" "ExchangePaymentMethod" NOT NULL,
    "collectedByMemberId" UUID,
    "responsibleUserId" UUID NOT NULL,
    "reversedAt" TIMESTAMP(3),
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "exchange_payments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "exchange_fee_rates" (
    "id" UUID NOT NULL,
    "category" "ExchangeCategory" NOT NULL,
    "duration" "ExchangeDuration" NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    "effectiveFrom" DATE NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "exchange_fee_rates_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "exchange_sync_state" (
    "stream" "ExchangeDirection" NOT NULL,
    "watermark" TIMESTAMP(3),
    "lastSuccessAt" TIMESTAMP(3),
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "exchange_sync_state_pkey" PRIMARY KEY ("stream")
);

-- CreateTable
CREATE TABLE "exchange_sync_runs" (
    "id" UUID NOT NULL,
    "stream" "ExchangeDirection" NOT NULL,
    "trigger" "ExchangeSyncTrigger" NOT NULL,
    "status" "ExchangeSyncStatus" NOT NULL,
    "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "finishedAt" TIMESTAMP(3),
    "windowFrom" DATE,
    "windowTo" DATE,
    "pages" INTEGER NOT NULL DEFAULT 0,
    "fetched" INTEGER NOT NULL DEFAULT 0,
    "inserted" INTEGER NOT NULL DEFAULT 0,
    "updated" INTEGER NOT NULL DEFAULT 0,
    "unchanged" INTEGER NOT NULL DEFAULT 0,
    "flagged" INTEGER NOT NULL DEFAULT 0,
    "error" TEXT,
    "triggeredById" UUID,

    CONSTRAINT "exchange_sync_runs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "exchange_participants_applicationId_key" ON "exchange_participants"("applicationId");

-- CreateIndex
CREATE INDEX "exchange_participants_direction_category_duration_idx" ON "exchange_participants"("direction", "category", "duration");

-- CreateIndex
CREATE INDEX "exchange_participants_dateApproved_idx" ON "exchange_participants"("dateApproved");

-- CreateIndex
CREATE INDEX "exchange_participants_dateRealized_idx" ON "exchange_participants"("dateRealized");

-- CreateIndex
CREATE UNIQUE INDEX "exchange_collections_participantId_key" ON "exchange_collections"("participantId");

-- CreateIndex
CREATE INDEX "exchange_payments_collectionId_idx" ON "exchange_payments"("collectionId");

-- CreateIndex
CREATE UNIQUE INDEX "exchange_fee_rates_category_duration_effectiveFrom_key" ON "exchange_fee_rates"("category", "duration", "effectiveFrom");

-- CreateIndex
CREATE INDEX "exchange_sync_runs_startedAt_idx" ON "exchange_sync_runs"("startedAt");

-- CreateIndex
CREATE UNIQUE INDEX "persons_gisPersonId_key" ON "persons"("gisPersonId");

-- AddForeignKey
ALTER TABLE "exchange_participants" ADD CONSTRAINT "exchange_participants_personId_fkey" FOREIGN KEY ("personId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_participantId_fkey" FOREIGN KEY ("participantId") REFERENCES "exchange_participants"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_feeRateId_fkey" FOREIGN KEY ("feeRateId") REFERENCES "exchange_fee_rates"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_revenueAccountId_fkey" FOREIGN KEY ("revenueAccountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_collectionId_fkey" FOREIGN KEY ("collectionId") REFERENCES "exchange_collections"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- Money rules.
ALTER TABLE "exchange_fee_rates" ADD CONSTRAINT "exchange_fee_rates_amount_positive" CHECK ("amount" > 0);
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_amount_positive" CHECK ("amount" > 0);
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_expected_positive" CHECK ("expectedAmount" IS NULL OR "expectedAmount" > 0);

-- The sync never deletes: participants, their amount-due records and payments are kept forever.
CREATE FUNCTION exchange_forbid_delete() RETURNS trigger AS $$
BEGIN
  RAISE EXCEPTION '% rows are never deleted', TG_TABLE_NAME;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER exchange_participants_no_delete BEFORE DELETE ON "exchange_participants"
  FOR EACH ROW EXECUTE FUNCTION exchange_forbid_delete();
CREATE TRIGGER exchange_collections_no_delete BEFORE DELETE ON "exchange_collections"
  FOR EACH ROW EXECUTE FUNCTION exchange_forbid_delete();
CREATE TRIGGER exchange_payments_no_delete BEFORE DELETE ON "exchange_payments"
  FOR EACH ROW EXECUTE FUNCTION exchange_forbid_delete();
