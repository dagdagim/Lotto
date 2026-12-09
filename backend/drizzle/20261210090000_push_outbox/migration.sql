ALTER TABLE "notifications" ADD COLUMN "pushed_at" timestamp with time zone;
--> statement-breakpoint
-- Everything already in the inbox counts as delivered, so enabling push sends nothing old.
UPDATE "notifications" SET "pushed_at" = "created_at";
--> statement-breakpoint
CREATE INDEX "notifications_push_pending_idx" ON "notifications" ("created_at") WHERE "pushed_at" IS NULL;
