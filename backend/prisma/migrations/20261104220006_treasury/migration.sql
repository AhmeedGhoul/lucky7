-- CreateEnum
CREATE TYPE "MovementNature" AS ENUM ('LOAN', 'CORRECTION');

-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "MovementType" ADD VALUE 'DEPOSIT';
ALTER TYPE "MovementType" ADD VALUE 'WITHDRAWAL';
ALTER TYPE "MovementType" ADD VALUE 'OPENING_BALANCE';

-- AlterTable
ALTER TABLE "payment_movements" ADD COLUMN     "nature" "MovementNature",
ADD COLUMN     "reversedAt" TIMESTAMP(3);

-- CreateTable
CREATE TABLE "reimbursement_allocations" (
    "id" UUID NOT NULL,
    "movementId" UUID NOT NULL,
    "financialEventId" UUID NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,

    CONSTRAINT "reimbursement_allocations_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "reimbursement_allocations_financialEventId_idx" ON "reimbursement_allocations"("financialEventId");

-- CreateIndex
CREATE UNIQUE INDEX "reimbursement_allocations_movementId_financialEventId_key" ON "reimbursement_allocations"("movementId", "financialEventId");

-- CreateIndex
CREATE INDEX "payment_movements_personId_type_idx" ON "payment_movements"("personId", "type");

-- AddForeignKey
ALTER TABLE "reimbursement_allocations" ADD CONSTRAINT "reimbursement_allocations_movementId_fkey" FOREIGN KEY ("movementId") REFERENCES "payment_movements"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reimbursement_allocations" ADD CONSTRAINT "reimbursement_allocations_financialEventId_fkey" FOREIGN KEY ("financialEventId") REFERENCES "financial_events"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- =====================================================================
-- Hand-written safety rules
-- =====================================================================

-- An allocation always settles a positive amount.
ALTER TABLE "reimbursement_allocations" ADD CONSTRAINT "reimbursement_allocations_amount_positive"
  CHECK ("amount" > 0);

-- Money can't be moved from a location to the same location.
ALTER TABLE "payment_movements" ADD CONSTRAINT "payment_movements_distinct_locations"
  CHECK ("fromAccountId" IS NULL OR "toAccountId" IS NULL OR "fromAccountId" <> "toAccountId");
