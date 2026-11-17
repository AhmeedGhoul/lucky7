-- V35: OGX applications accepted in GIS (not yet approved) are kept as a forecast, on the same
-- participant row that becomes the approved one. Nothing posts.
ALTER TABLE "exchange_participants" ADD COLUMN "dateAccepted" TIMESTAMP(3);
ALTER TABLE "exchange_participants" ADD COLUMN "leftAcceptedAt" TIMESTAMP(3);
CREATE INDEX "exchange_participants_dateAccepted_idx" ON "exchange_participants"("dateAccepted");
