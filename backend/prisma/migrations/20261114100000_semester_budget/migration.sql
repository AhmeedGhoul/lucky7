-- Spec §10 / V25: one budget per semester, monthly planned amounts per account, change history.
-- A budget never posts: actuals come only from journal lines.
CREATE TYPE "BudgetChangeSource" AS ENUM ('IMPORT', 'EDIT');

CREATE TABLE "budgets" (
    "id" UUID NOT NULL,
    "semesterId" UUID NOT NULL,
    "sourceFileName" TEXT,
    "createdById" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "budgets_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "budgets_semesterId_key" ON "budgets"("semesterId");
ALTER TABLE "budgets" ADD CONSTRAINT "budgets_semesterId_fkey" FOREIGN KEY ("semesterId") REFERENCES "semesters"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "budgets" ADD CONSTRAINT "budgets_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE "budget_lines" (
    "id" UUID NOT NULL,
    "budgetId" UUID NOT NULL,
    "accountId" UUID NOT NULL,
    "month" DATE NOT NULL,
    "amount" DECIMAL(14,3) NOT NULL,
    CONSTRAINT "budget_lines_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "budget_lines_budgetId_accountId_month_key" ON "budget_lines"("budgetId", "accountId", "month");
CREATE INDEX "budget_lines_budgetId_idx" ON "budget_lines"("budgetId");
ALTER TABLE "budget_lines" ADD CONSTRAINT "budget_lines_budgetId_fkey" FOREIGN KEY ("budgetId") REFERENCES "budgets"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "budget_lines" ADD CONSTRAINT "budget_lines_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "budget_lines" ADD CONSTRAINT "budget_lines_amount_non_negative" CHECK ("amount" >= 0);
ALTER TABLE "budget_lines" ADD CONSTRAINT "budget_lines_month_first_day" CHECK (EXTRACT(DAY FROM "month") = 1);

CREATE TABLE "budget_changes" (
    "id" UUID NOT NULL,
    "budgetId" UUID NOT NULL,
    "accountId" UUID NOT NULL,
    "month" DATE NOT NULL,
    "oldAmount" DECIMAL(14,3),
    "newAmount" DECIMAL(14,3) NOT NULL,
    "reason" TEXT,
    "source" "BudgetChangeSource" NOT NULL,
    "changedById" UUID NOT NULL,
    "changedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "budget_changes_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "budget_changes_budgetId_accountId_idx" ON "budget_changes"("budgetId", "accountId");
ALTER TABLE "budget_changes" ADD CONSTRAINT "budget_changes_budgetId_fkey" FOREIGN KEY ("budgetId") REFERENCES "budgets"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "budget_changes" ADD CONSTRAINT "budget_changes_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "chart_of_accounts"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "budget_changes" ADD CONSTRAINT "budget_changes_changedById_fkey" FOREIGN KEY ("changedById") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "budget_changes" ADD CONSTRAINT "budget_changes_amounts_non_negative" CHECK ("newAmount" >= 0 AND ("oldAmount" IS NULL OR "oldAmount" >= 0));
