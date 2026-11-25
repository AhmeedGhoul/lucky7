-- V41: an exchange payment of 0 is allowed (recorded on the participant, nothing posts).
ALTER TABLE "exchange_payments" DROP CONSTRAINT "exchange_payments_amount_positive";
ALTER TABLE "exchange_payments" ADD CONSTRAINT "exchange_payments_amount_non_negative" CHECK ("amount" >= 0);
