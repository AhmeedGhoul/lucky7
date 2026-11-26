-- V42: a new term can start from new values for UIB, Attijari and Petty Cash.
ALTER TYPE "MovementType" ADD VALUE 'TERM_OPENING';

CREATE TABLE "term_openings" (
    "id" UUID NOT NULL,
    "termStartYear" INTEGER NOT NULL,
    "location" TEXT NOT NULL,
    "mode" TEXT NOT NULL,
    "bookAmount" DECIMAL(14,3) NOT NULL,
    "startAmount" DECIMAL(14,3) NOT NULL,
    "movementId" UUID,
    "decidedById" UUID NOT NULL,
    "decidedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "term_openings_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "term_openings_location_check" CHECK ("location" IN ('BANK_1', 'BANK_2', 'PETTY_CASH')),
    CONSTRAINT "term_openings_mode_check" CHECK ("mode" IN ('KEEP', 'SET')),
    CONSTRAINT "term_openings_start_non_negative" CHECK ("startAmount" >= 0)
);
CREATE UNIQUE INDEX "term_openings_movementId_key" ON "term_openings"("movementId");
CREATE UNIQUE INDEX "term_openings_termStartYear_location_key" ON "term_openings"("termStartYear", "location");
ALTER TABLE "term_openings" ADD CONSTRAINT "term_openings_decidedById_fkey" FOREIGN KEY ("decidedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
