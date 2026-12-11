-- Nati Wallet: members top up by Telebirr / CBE transfer, an admin approves the
-- deposit, and tickets are paid from the balance.
ALTER TYPE "payment_method" ADD VALUE IF NOT EXISTS 'wallet';--> statement-breakpoint
CREATE TYPE "deposit_channel" AS ENUM ('telebirr', 'cbe');--> statement-breakpoint
CREATE TYPE "deposit_status" AS ENUM ('pending', 'approved', 'rejected');--> statement-breakpoint
CREATE TYPE "wallet_entry_kind" AS ENUM ('deposit', 'ticket_purchase', 'refund');--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "wallet_balance_minor" integer DEFAULT 0 NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ADD CONSTRAINT "users_wallet_balance_non_negative" CHECK ("wallet_balance_minor" >= 0);--> statement-breakpoint
CREATE TABLE "wallet_deposits" (
  "id" text PRIMARY KEY,
  "user_id" text NOT NULL REFERENCES "users"("id"),
  "channel" "deposit_channel" NOT NULL,
  "amount_minor" integer NOT NULL,
  "approved_amount_minor" integer,
  "transaction_id" text,
  "screenshot" bytea,
  "screenshot_mime" text,
  "status" "deposit_status" DEFAULT 'pending' NOT NULL,
  "rejection_reason" text,
  "reviewed_by" text REFERENCES "admins"("id"),
  "reviewed_at" timestamp with time zone,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL,
  "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT "wallet_deposits_amount_positive" CHECK ("amount_minor" > 0),
  CONSTRAINT "wallet_deposits_has_proof" CHECK ("transaction_id" IS NOT NULL OR "screenshot" IS NOT NULL)
);--> statement-breakpoint
CREATE INDEX "wallet_deposits_status_idx" ON "wallet_deposits" ("status", "created_at");--> statement-breakpoint
CREATE INDEX "wallet_deposits_user_idx" ON "wallet_deposits" ("user_id", "created_at");--> statement-breakpoint
CREATE UNIQUE INDEX "wallet_deposits_txn_uq" ON "wallet_deposits" ("channel", lower("transaction_id"))
  WHERE "transaction_id" IS NOT NULL AND "status" <> 'rejected';--> statement-breakpoint
CREATE TABLE "wallet_ledger" (
  "id" text PRIMARY KEY,
  "user_id" text NOT NULL REFERENCES "users"("id"),
  "kind" "wallet_entry_kind" NOT NULL,
  "delta_minor" integer NOT NULL,
  "balance_after_minor" integer NOT NULL,
  "deposit_id" text REFERENCES "wallet_deposits"("id"),
  "payment_intent_id" text REFERENCES "payment_intents"("id"),
  "note" text DEFAULT '' NOT NULL,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL
);--> statement-breakpoint
CREATE INDEX "wallet_ledger_user_idx" ON "wallet_ledger" ("user_id", "created_at");--> statement-breakpoint
CREATE UNIQUE INDEX "wallet_ledger_deposit_uq" ON "wallet_ledger" ("deposit_id") WHERE "deposit_id" IS NOT NULL;--> statement-breakpoint
CREATE UNIQUE INDEX "wallet_ledger_intent_kind_uq" ON "wallet_ledger" ("payment_intent_id", "kind") WHERE "payment_intent_id" IS NOT NULL;
