ALTER TYPE "notification_type" ADD VALUE IF NOT EXISTS 'new_auction';
--> statement-breakpoint
ALTER TABLE "auctions" ADD COLUMN "announced_at" timestamp with time zone;
--> statement-breakpoint
ALTER TABLE "auctions" ADD COLUMN "reminder_stage" smallint;
--> statement-breakpoint
-- Lots members can already see count as announced, so enabling this sends no old "new prize"
-- notices. Drafts and queued Super Bids are announced when they go public.
UPDATE "auctions" SET "announced_at" = "created_at" WHERE "status" IN ('upcoming', 'live', 'completed', 'cancelled');
--> statement-breakpoint
-- Live lots already inside a reminder window count as reminded for it (stages: 0 = 2 days,
-- 1 = 1 day, 2 = 10 hours, 3 = 1 hour, 4 = 30 seconds; see src/lifecycle/reminders.ts).
UPDATE "auctions" SET "reminder_stage" = CASE
    WHEN "closes_at" - now() <= interval '30 seconds' THEN 4
    WHEN "closes_at" - now() <= interval '1 hour' THEN 3
    WHEN "closes_at" - now() <= interval '10 hours' THEN 2
    WHEN "closes_at" - now() <= interval '1 day' THEN 1
    WHEN "closes_at" - now() <= interval '2 days' THEN 0
  END
WHERE "status" = 'live';
