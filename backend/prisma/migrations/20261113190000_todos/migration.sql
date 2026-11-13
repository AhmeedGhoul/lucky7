-- Spec §12: To-Do list. Never posts.
CREATE TYPE "TodoStatus" AS ENUM ('TODO', 'IN_PROGRESS', 'DONE');
CREATE TYPE "TodoPriority" AS ENUM ('LOW', 'MEDIUM', 'HIGH');

CREATE TABLE "todo_items" (
    "id" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "dueDate" DATE,
    "priority" "TodoPriority" NOT NULL DEFAULT 'MEDIUM',
    "status" "TodoStatus" NOT NULL DEFAULT 'TODO',
    "responsibleUserId" UUID NOT NULL,
    "expectedAmount" DECIMAL(14,3),
    "suggestedAccountId" UUID,
    "personId" UUID,
    "completedAt" TIMESTAMP(3),
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "todo_items_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "todo_items_status_dueDate_idx" ON "todo_items"("status", "dueDate");
CREATE INDEX "todo_items_responsibleUserId_idx" ON "todo_items"("responsibleUserId");
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_responsibleUserId_fkey" FOREIGN KEY ("responsibleUserId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_suggestedAccountId_fkey" FOREIGN KEY ("suggestedAccountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_personId_fkey" FOREIGN KEY ("personId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_title_not_blank" CHECK (length(trim("title")) > 0);
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_expected_amount_positive" CHECK ("expectedAmount" IS NULL OR "expectedAmount" > 0);
-- Done items say when; others don't.
ALTER TABLE "todo_items" ADD CONSTRAINT "todo_items_completed_when_done" CHECK (("status" = 'DONE') = ("completedAt" IS NOT NULL));
