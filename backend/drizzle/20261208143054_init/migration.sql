CREATE TYPE "admin_role" AS ENUM('super_admin', 'operator', 'support');--> statement-breakpoint
CREATE TYPE "auction_category" AS ENUM('electronics', 'vehicles', 'home_living', 'luxury', 'gaming');--> statement-breakpoint
CREATE TYPE "auction_status" AS ENUM('draft', 'queued', 'upcoming', 'live', 'completed', 'cancelled');--> statement-breakpoint
CREATE TYPE "bid_status" AS ENUM('currently_unique', 'duplicate', 'won', 'not_won', 'closed_no_winner');--> statement-breakpoint
CREATE TYPE "kyc_status" AS ENUM('unverified', 'pending_review', 'verified');--> statement-breakpoint
CREATE TYPE "notification_type" AS ENUM('payment_success', 'bid_accepted', 'bid_status_changed', 'auction_closing_soon', 'results_available', 'winner_announced', 'delivery_update');--> statement-breakpoint
CREATE TYPE "payment_method" AS ENUM('telebirr', 'cbe_birr', 'chapa', 'bank_card');--> statement-breakpoint
CREATE TYPE "payment_status" AS ENUM('awaiting_provider', 'verified', 'failed', 'reconciliation_pending', 'refunded');--> statement-breakpoint
CREATE TYPE "support_category" AS ENUM('payment_issue', 'ticket_or_bid_issue', 'winner_or_delivery', 'account_verification');--> statement-breakpoint
CREATE TYPE "support_status" AS ENUM('open', 'in_progress', 'resolved', 'closed');--> statement-breakpoint
CREATE TYPE "user_status" AS ENUM('active', 'suspended', 'deleted');--> statement-breakpoint
CREATE TYPE "winner_status" AS ENUM('pending_audit', 'audited', 'delivered', 'collected');--> statement-breakpoint
CREATE SEQUENCE "public"."lot_ref_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 START WITH 100 CACHE 1;--> statement-breakpoint
CREATE SEQUENCE "public"."receipt_ref_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 START WITH 90000 CACHE 1;--> statement-breakpoint
CREATE SEQUENCE "public"."support_ref_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 START WITH 100 CACHE 1;--> statement-breakpoint
CREATE SEQUENCE "public"."ticket_ref_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 START WITH 90000 CACHE 1;--> statement-breakpoint
CREATE TABLE "admins" (
	"id" text PRIMARY KEY,
	"email" text NOT NULL UNIQUE,
	"full_name" text NOT NULL,
	"password_hash" text NOT NULL,
	"role" "admin_role" DEFAULT 'operator'::"admin_role" NOT NULL,
	"active" boolean DEFAULT true NOT NULL,
	"last_login_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "auctions" (
	"id" text PRIMARY KEY,
	"lot_code" text NOT NULL UNIQUE,
	"title" text NOT NULL,
	"subtitle" text DEFAULT '' NOT NULL,
	"description" text DEFAULT '' NOT NULL,
	"category" "auction_category" NOT NULL,
	"status" "auction_status" DEFAULT 'draft'::"auction_status" NOT NULL,
	"retail_value_etb" integer NOT NULL,
	"ticket_price_minor" integer DEFAULT 5000 NOT NULL,
	"images" jsonb DEFAULT '[]' NOT NULL,
	"condition" text DEFAULT '' NOT NULL,
	"warranty_summary" text DEFAULT '' NOT NULL,
	"specs" jsonb DEFAULT '[]' NOT NULL,
	"opens_at" timestamp with time zone NOT NULL,
	"closes_at" timestamp with time zone NOT NULL,
	"is_featured" boolean DEFAULT false NOT NULL,
	"is_super_bid" boolean DEFAULT false NOT NULL,
	"super_run_minutes" integer,
	"queue_position" integer,
	"is_admin_flash" boolean DEFAULT false NOT NULL,
	"flash_minutes" integer,
	"pre_flash_closes_at" timestamp with time zone,
	"tickets_issued" integer DEFAULT 0 NOT NULL,
	"participants_count" integer DEFAULT 0 NOT NULL,
	"winner_summary_text" text,
	"closing_soon_notified_at" timestamp with time zone,
	"settled_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "auctions_ticket_price_positive" CHECK ("ticket_price_minor" > 0),
	CONSTRAINT "auctions_window_valid" CHECK ("closes_at" > "opens_at")
);
--> statement-breakpoint
CREATE TABLE "audit_logs" (
	"id" serial PRIMARY KEY,
	"admin_id" text,
	"action" text NOT NULL,
	"entity_type" text NOT NULL,
	"entity_id" text,
	"details" jsonb DEFAULT '{}' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "bid_entries" (
	"id" text PRIMARY KEY,
	"ticket_id" text NOT NULL UNIQUE,
	"user_id" text NOT NULL,
	"auction_id" text NOT NULL,
	"amount" numeric(4,2) NOT NULL,
	"status" "bid_status" NOT NULL,
	"was_previously_unique" boolean DEFAULT false NOT NULL,
	"status_updated_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "bid_entries_amount_range" CHECK ("amount" >= 0.01 AND "amount" <= 99.99)
);
--> statement-breakpoint
CREATE TABLE "device_tokens" (
	"token" text PRIMARY KEY,
	"user_id" text NOT NULL,
	"platform" text DEFAULT 'unknown' NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "faqs" (
	"id" text PRIMARY KEY,
	"question" text NOT NULL,
	"answer" text NOT NULL,
	"category" text NOT NULL,
	"sort_order" integer DEFAULT 0 NOT NULL,
	"published" boolean DEFAULT true NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "notifications" (
	"id" text PRIMARY KEY,
	"user_id" text NOT NULL,
	"type" "notification_type" NOT NULL,
	"title" text NOT NULL,
	"body" text NOT NULL,
	"is_read" boolean DEFAULT false NOT NULL,
	"auction_id" text,
	"ticket_reference" text,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "otp_challenges" (
	"id" serial PRIMARY KEY,
	"phone_e164" text NOT NULL,
	"code_hash" text NOT NULL,
	"attempts" integer DEFAULT 0 NOT NULL,
	"expires_at" timestamp with time zone NOT NULL,
	"consumed_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "password_resets" (
	"token_hash" text PRIMARY KEY,
	"user_id" text NOT NULL,
	"expires_at" timestamp with time zone NOT NULL,
	"used_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "payment_intents" (
	"id" text PRIMARY KEY,
	"user_id" text NOT NULL,
	"auction_id" text NOT NULL,
	"idempotency_key" text NOT NULL,
	"method" "payment_method" NOT NULL,
	"amount_minor" integer NOT NULL,
	"bid_amount" numeric(4,2) NOT NULL,
	"status" "payment_status" DEFAULT 'awaiting_provider'::"payment_status" NOT NULL,
	"receipt_id" text NOT NULL UNIQUE,
	"provider_reference" text,
	"failure_reason" text,
	"verified_at" timestamp with time zone,
	"refunded_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "support_tickets" (
	"id" text PRIMARY KEY,
	"code" text NOT NULL UNIQUE,
	"user_id" text NOT NULL,
	"category" "support_category" NOT NULL,
	"subject" text NOT NULL,
	"description" text NOT NULL,
	"reference_code" text,
	"status" "support_status" DEFAULT 'open'::"support_status" NOT NULL,
	"admin_response" text,
	"responded_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "tickets" (
	"id" text PRIMARY KEY,
	"reference" text NOT NULL UNIQUE,
	"user_id" text NOT NULL,
	"auction_id" text NOT NULL,
	"payment_intent_id" text NOT NULL UNIQUE,
	"issued_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "users" (
	"id" text PRIMARY KEY,
	"full_name" text NOT NULL,
	"phone_e164" text NOT NULL UNIQUE,
	"email" text UNIQUE,
	"password_hash" text,
	"city" text DEFAULT 'Addis Ababa' NOT NULL,
	"phone_verified" boolean DEFAULT false NOT NULL,
	"kyc_status" "kyc_status" DEFAULT 'unverified'::"kyc_status" NOT NULL,
	"winner_public_consent" boolean DEFAULT false NOT NULL,
	"notify_bid_status" boolean DEFAULT true NOT NULL,
	"notify_closing_soon" boolean DEFAULT true NOT NULL,
	"notify_winners" boolean DEFAULT true NOT NULL,
	"notify_payments" boolean DEFAULT true NOT NULL,
	"status" "user_status" DEFAULT 'active'::"user_status" NOT NULL,
	"last_seen_at" timestamp with time zone,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "winners" (
	"id" text PRIMARY KEY,
	"auction_id" text NOT NULL UNIQUE,
	"bid_entry_id" text,
	"user_id" text,
	"winning_amount" numeric(4,2) NOT NULL,
	"status" "winner_status" DEFAULT 'pending_audit'::"winner_status" NOT NULL,
	"published" boolean DEFAULT false NOT NULL,
	"winner_display_label" text NOT NULL,
	"winner_city" text DEFAULT '' NOT NULL,
	"public_consent" boolean DEFAULT false NOT NULL,
	"total_verified_entries" integer DEFAULT 0 NOT NULL,
	"closed_at" timestamp with time zone NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX "auctions_status_closes_idx" ON "auctions" ("status","closes_at");--> statement-breakpoint
CREATE INDEX "auctions_queue_idx" ON "auctions" ("status","queue_position");--> statement-breakpoint
CREATE INDEX "audit_logs_created_idx" ON "audit_logs" ("created_at");--> statement-breakpoint
CREATE INDEX "bid_entries_auction_amount_idx" ON "bid_entries" ("auction_id","amount");--> statement-breakpoint
CREATE INDEX "bid_entries_user_idx" ON "bid_entries" ("user_id","created_at");--> statement-breakpoint
CREATE INDEX "notifications_user_idx" ON "notifications" ("user_id","created_at");--> statement-breakpoint
CREATE INDEX "otp_phone_idx" ON "otp_challenges" ("phone_e164","created_at");--> statement-breakpoint
CREATE UNIQUE INDEX "payment_intents_user_idem_uq" ON "payment_intents" ("user_id","idempotency_key");--> statement-breakpoint
CREATE INDEX "payment_intents_status_idx" ON "payment_intents" ("status","created_at");--> statement-breakpoint
CREATE INDEX "payment_intents_user_idx" ON "payment_intents" ("user_id","created_at");--> statement-breakpoint
CREATE INDEX "support_tickets_user_idx" ON "support_tickets" ("user_id","created_at");--> statement-breakpoint
CREATE INDEX "support_tickets_status_idx" ON "support_tickets" ("status","created_at");--> statement-breakpoint
CREATE INDEX "tickets_auction_idx" ON "tickets" ("auction_id");--> statement-breakpoint
CREATE INDEX "users_created_idx" ON "users" ("created_at");--> statement-breakpoint
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_admin_id_admins_id_fkey" FOREIGN KEY ("admin_id") REFERENCES "admins"("id");--> statement-breakpoint
ALTER TABLE "bid_entries" ADD CONSTRAINT "bid_entries_ticket_id_tickets_id_fkey" FOREIGN KEY ("ticket_id") REFERENCES "tickets"("id");--> statement-breakpoint
ALTER TABLE "bid_entries" ADD CONSTRAINT "bid_entries_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id");--> statement-breakpoint
ALTER TABLE "bid_entries" ADD CONSTRAINT "bid_entries_auction_id_auctions_id_fkey" FOREIGN KEY ("auction_id") REFERENCES "auctions"("id");--> statement-breakpoint
ALTER TABLE "device_tokens" ADD CONSTRAINT "device_tokens_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE;--> statement-breakpoint
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE;--> statement-breakpoint
ALTER TABLE "password_resets" ADD CONSTRAINT "password_resets_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE;--> statement-breakpoint
ALTER TABLE "payment_intents" ADD CONSTRAINT "payment_intents_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id");--> statement-breakpoint
ALTER TABLE "payment_intents" ADD CONSTRAINT "payment_intents_auction_id_auctions_id_fkey" FOREIGN KEY ("auction_id") REFERENCES "auctions"("id");--> statement-breakpoint
ALTER TABLE "support_tickets" ADD CONSTRAINT "support_tickets_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id");--> statement-breakpoint
ALTER TABLE "tickets" ADD CONSTRAINT "tickets_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id");--> statement-breakpoint
ALTER TABLE "tickets" ADD CONSTRAINT "tickets_auction_id_auctions_id_fkey" FOREIGN KEY ("auction_id") REFERENCES "auctions"("id");--> statement-breakpoint
ALTER TABLE "tickets" ADD CONSTRAINT "tickets_payment_intent_id_payment_intents_id_fkey" FOREIGN KEY ("payment_intent_id") REFERENCES "payment_intents"("id");--> statement-breakpoint
ALTER TABLE "winners" ADD CONSTRAINT "winners_auction_id_auctions_id_fkey" FOREIGN KEY ("auction_id") REFERENCES "auctions"("id");--> statement-breakpoint
ALTER TABLE "winners" ADD CONSTRAINT "winners_bid_entry_id_bid_entries_id_fkey" FOREIGN KEY ("bid_entry_id") REFERENCES "bid_entries"("id");--> statement-breakpoint
ALTER TABLE "winners" ADD CONSTRAINT "winners_user_id_users_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id");