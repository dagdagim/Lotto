-- Hosted checkout (Chapa / MeskelPay): which provider took the payment and the
-- page the member pays on, so an unfinished checkout can be resumed.
ALTER TABLE "payment_intents" ADD COLUMN IF NOT EXISTS "provider" text;--> statement-breakpoint
ALTER TABLE "payment_intents" ADD COLUMN IF NOT EXISTS "checkout_url" text;
