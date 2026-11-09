-- P4 receipts and proof (R3): attachments on exchange payments, plus integrity checks.
-- AlterTable
ALTER TABLE "attachments" ADD COLUMN     "exchangePaymentId" UUID;

-- CreateIndex
CREATE INDEX "attachments_financialEventId_idx" ON "attachments"("financialEventId");

-- CreateIndex
CREATE INDEX "attachments_exchangePaymentId_idx" ON "attachments"("exchangePaymentId");

-- AddForeignKey
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_exchangePaymentId_fkey" FOREIGN KEY ("exchangePaymentId") REFERENCES "exchange_payments"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- A receipt belongs to exactly one record (decision A17: JPG/PNG/PDF, at most 10 MB).
-- Replaces the ledger_core rule, now with exchange payments as a fourth possible owner.
ALTER TABLE "attachments" DROP CONSTRAINT "attachments_exactly_one_owner";
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_exactly_one_owner" CHECK (
  num_nonnulls("financialEventId", "paymentMovementId", "reconciliationId", "exchangePaymentId") = 1
);
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_size_check" CHECK ("sizeBytes" > 0 AND "sizeBytes" <= 10485760);
ALTER TABLE "attachments" ADD CONSTRAINT "attachments_mime_check" CHECK ("mimeType" IN ('image/jpeg', 'image/png', 'application/pdf'));
