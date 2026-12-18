-- Telegram Mini App sign-in: a member who signed in once inside the Mini App
-- has their Telegram user id linked, and later opens sign them in directly.
ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "telegram_user_id" bigint;--> statement-breakpoint
CREATE UNIQUE INDEX IF NOT EXISTS "users_telegram_user_id_uq" ON "users" ("telegram_user_id");
