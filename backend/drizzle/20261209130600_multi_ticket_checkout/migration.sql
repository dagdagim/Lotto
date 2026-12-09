ALTER TABLE "tickets" DROP CONSTRAINT "tickets_payment_intent_id_key";
--> statement-breakpoint
CREATE TABLE "payment_intent_bids" (
	"payment_intent_id" text NOT NULL,
	"position" integer NOT NULL,
	"bid_amount" numeric(4,2) NOT NULL
);
--> statement-breakpoint
CREATE UNIQUE INDEX "payment_intent_bids_position_uq" ON "payment_intent_bids" ("payment_intent_id","position");
--> statement-breakpoint
CREATE UNIQUE INDEX "payment_intent_bids_amount_uq" ON "payment_intent_bids" ("payment_intent_id","bid_amount");
--> statement-breakpoint
CREATE INDEX "tickets_payment_intent_idx" ON "tickets" ("payment_intent_id");
--> statement-breakpoint
ALTER TABLE "payment_intent_bids" ADD CONSTRAINT "payment_intent_bids_payment_intent_id_payment_intents_id_fkey" FOREIGN KEY ("payment_intent_id") REFERENCES "payment_intents"("id") ON DELETE CASCADE;
