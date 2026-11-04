-- CreateTable
CREATE TABLE "semesters" (
    "id" UUID NOT NULL,
    "label" TEXT NOT NULL,
    "startDate" DATE NOT NULL,
    "endDate" DATE NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "semesters_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "semesters_label_key" ON "semesters"("label");

-- A semester ends on or after the day it starts.
ALTER TABLE "semesters" ADD CONSTRAINT "semesters_dates_ordered" CHECK ("endDate" >= "startDate");
