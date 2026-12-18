-- Support conversations: every message on a ticket (the member's follow-ups
-- and each support reply) is kept, oldest first, instead of one reply that the
-- next one replaces. support_tickets.admin_response stays as the latest reply
-- for app versions that only read that column.
CREATE TYPE "support_author" AS ENUM ('member', 'support');--> statement-breakpoint
CREATE TABLE "support_messages" (
  "id" text PRIMARY KEY,
  "ticket_id" text NOT NULL REFERENCES "support_tickets"("id") ON DELETE CASCADE,
  "author" "support_author" NOT NULL,
  "admin_id" text REFERENCES "admins"("id"),
  "body" text NOT NULL,
  "created_at" timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT "support_messages_body_not_blank" CHECK (length(trim("body")) > 0)
);--> statement-breakpoint
CREATE INDEX "support_messages_ticket_idx" ON "support_messages" ("ticket_id", "created_at");--> statement-breakpoint
INSERT INTO "support_messages" ("id", "ticket_id", "author", "body", "created_at")
SELECT 'msg_' || substr(md5("id"), 1, 20), "id", 'support', "admin_response", coalesce("responded_at", "updated_at")
FROM "support_tickets"
WHERE "admin_response" IS NOT NULL AND length(trim("admin_response")) > 0;
