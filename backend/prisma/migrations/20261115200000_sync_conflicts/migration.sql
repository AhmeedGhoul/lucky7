-- V31: offline edit conflicts reported by the phones; never touches financial data.
CREATE TYPE "SyncConflictStatus" AS ENUM ('OPEN', 'RESOLVED');
CREATE TYPE "SyncConflictResolution" AS ENUM ('KEEP_SERVER', 'APPLY_MINE');

CREATE TABLE "sync_conflicts" (
    "id" UUID NOT NULL,
    "userId" UUID NOT NULL,
    "clientChangeId" TEXT NOT NULL,
    "entityType" TEXT NOT NULL,
    "entityId" UUID,
    "label" TEXT NOT NULL,
    "attempted" JSONB,
    "changedById" UUID,
    "changedAt" TIMESTAMP(3),
    "status" "SyncConflictStatus" NOT NULL DEFAULT 'OPEN',
    "resolution" "SyncConflictResolution",
    "resolvedById" UUID,
    "resolvedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "sync_conflicts_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "sync_conflicts_userId_clientChangeId_key" ON "sync_conflicts"("userId", "clientChangeId");
CREATE INDEX "sync_conflicts_status_createdAt_idx" ON "sync_conflicts"("status", "createdAt");

ALTER TABLE "sync_conflicts" ADD CONSTRAINT "sync_conflicts_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "sync_conflicts" ADD CONSTRAINT "sync_conflicts_changedById_fkey" FOREIGN KEY ("changedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "sync_conflicts" ADD CONSTRAINT "sync_conflicts_resolvedById_fkey" FOREIGN KEY ("resolvedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
