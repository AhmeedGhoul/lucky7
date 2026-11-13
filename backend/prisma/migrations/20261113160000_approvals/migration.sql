-- V17: Finance Manager changes wait for VP Finance.
CREATE TYPE "ApprovalKind" AS ENUM ('TRANSACTION_DONE', 'TRANSACTION_REVERSE', 'TREASURY_OPERATION', 'MOVEMENT_REVERSE', 'EXCHANGE_PAYMENT', 'EXCHANGE_PAYMENT_REVERSE', 'EXCHANGE_CONTRACT');
CREATE TYPE "ApprovalStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED', 'CANCELLED');

CREATE TABLE "approval_requests" (
    "id" UUID NOT NULL,
    "kind" "ApprovalKind" NOT NULL,
    "status" "ApprovalStatus" NOT NULL DEFAULT 'PENDING',
    "payload" JSONB NOT NULL,
    "summary" TEXT NOT NULL,
    "amount" DECIMAL(14,3),
    "targetId" UUID,
    "requestedById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "decidedById" UUID,
    "decidedAt" TIMESTAMP(3),
    "note" TEXT,
    "resultId" UUID,
    CONSTRAINT "approval_requests_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "approval_requests_status_createdAt_idx" ON "approval_requests"("status", "createdAt");
CREATE INDEX "approval_requests_targetId_idx" ON "approval_requests"("targetId");

ALTER TABLE "approval_requests" ADD CONSTRAINT "approval_requests_requestedById_fkey" FOREIGN KEY ("requestedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "approval_requests" ADD CONSTRAINT "approval_requests_decidedById_fkey" FOREIGN KEY ("decidedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- A decision has a decider and a time; a rejection always has a note.
ALTER TABLE "approval_requests" ADD CONSTRAINT "approval_requests_decision_complete"
  CHECK (("status" = 'PENDING') = ("decidedAt" IS NULL));
ALTER TABLE "approval_requests" ADD CONSTRAINT "approval_requests_reject_has_note"
  CHECK ("status" <> 'REJECTED' OR length(trim("note")) > 0);
-- At most one waiting request per record and kind.
CREATE UNIQUE INDEX "approval_requests_one_pending" ON "approval_requests"("kind", "targetId") WHERE "status" = 'PENDING' AND "targetId" IS NOT NULL;
