-- V10: who keeps an exchange participant's signed contract (a person from People).

-- AlterTable
ALTER TABLE "exchange_collections" ADD COLUMN "contractHolderId" UUID;

-- AddForeignKey
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_contractHolderId_fkey" FOREIGN KEY ("contractHolderId") REFERENCES "persons"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- A holder only for a signed contract.
ALTER TABLE "exchange_collections" ADD CONSTRAINT "exchange_collections_holder_only_if_signed"
  CHECK ("contractHolderId" IS NULL OR "contractSigned" = true);
