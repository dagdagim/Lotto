CREATE TABLE "auction_categories" (
	"slug" text PRIMARY KEY,
	"name" text NOT NULL UNIQUE,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
INSERT INTO "auction_categories" ("slug", "name") VALUES
	('electronics', 'Electronics'),
	('vehicles', 'Mobility'),
	('home_living', 'Home & Coffee'),
	('luxury', 'Watches'),
	('gaming', 'Gaming');
--> statement-breakpoint
ALTER TABLE "auctions" ALTER COLUMN "category" SET DATA TYPE text USING "category"::text;--> statement-breakpoint
ALTER TABLE "auctions" ADD CONSTRAINT "auctions_category_auction_categories_slug_fkey" FOREIGN KEY ("category") REFERENCES "auction_categories"("slug");--> statement-breakpoint
DROP TYPE "auction_category";