-- AlterTable
ALTER TABLE "exchange_payments" ADD COLUMN     "description" TEXT,
ADD COLUMN     "reversalReason" TEXT,
ADD COLUMN     "reversedById" UUID;

-- AddForeignKey
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_collectedByMemberId_fkey" FOREIGN KEY ("collectedByMemberId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_responsibleUserId_fkey" FOREIGN KEY ("responsibleUserId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_reversedById_fkey" FOREIGN KEY ("reversedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- The cash holder only exists for cash payments (VP §8.2).
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_member_only_for_cash"
  CHECK ("collectedByMemberId" IS NULL OR "method" = 'CASH');
-- A reversal always records who and why.
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_reversal_complete"
  CHECK (("reversedAt" IS NULL) = ("reversedById" IS NULL) AND ("reversedAt" IS NULL) = ("reversalReason" IS NULL));
