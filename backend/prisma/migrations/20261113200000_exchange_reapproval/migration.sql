-- V22: re-approved OGX participants (amount due 0, not counted by the National Committee) and the
-- "reported to the National Committee" answer.
ALTER TYPE "ApprovalKind" ADD VALUE 'EXCHANGE_REAPPROVAL';

ALTER TABLE "exchange_collections"
    ADD COLUMN "reapprovedAt" TIMESTAMP(3),
    ADD COLUMN "reapprovedById" UUID,
    ADD COLUMN "reportedToNc" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN "reportedToNcAt" TIMESTAMP(3);

ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_reapprovedById_fkey" FOREIGN KEY ("reapprovedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
-- Re-approved: who and when go together. The stored amount due is kept (it must stay > 0); the
-- API shows and counts it as 0 while re-approved, and "Undo" brings it back unchanged.
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_reapproval_complete" CHECK (("reapprovedAt" IS NULL) = ("reapprovedById" IS NULL));
-- Only a re-approved participant can be reported, and a report says when.
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_reported_needs_reapproval" CHECK (NOT "reportedToNc" OR "reapprovedAt" IS NOT NULL);
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_reported_when" CHECK ("reportedToNc" = ("reportedToNcAt" IS NOT NULL));
