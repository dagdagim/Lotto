# Nati Lotto API

NestJS 12 + Drizzle ORM + PostgreSQL. Base path `/v1`.

```bash
cp .env.example .env
npm install
npm run db:seed -- --reset   # migrate + demo data (refuses to run on a non-empty DB without --reset)
npm run start:dev            # http://localhost:4100/v1/health
npm test
```

Migrations run automatically at startup. After a schema change in `src/db/schema.ts`: `npm run db:generate -- --name=<change>` and review the SQL in `drizzle/`.

## How it works

- **Checkout** (`POST /auctions/:id/checkout-bid`, `Idempotency-Key` header): verifies the 50 ETB payment first, then in one transaction, with the auction row locked, issues the ticket, records the bid, and turns any `CURRENTLY_UNIQUE` bid on the same amount into `DUPLICATE`. Replaying a key returns the same ticket. A captured payment whose ticket couldn't be issued goes to `reconciliation_pending`; retrying the same key, or an admin, completes it.
- **Uniqueness is never exposed before payment.** There is no endpoint that reveals bid frequency to customers; the distribution is admin-only.
- **Lifecycle** (`src/lifecycle`, every 10 s): opens upcoming lots, settles closed ones (lowest amount placed exactly once wins; otherwise no winner), promotes the next queued **Super Bid** when none is live, and sends "closing soon" alerts. Every step locks what it changes, so several instances are safe.
- **Auth**: bearer JWTs from `@nestjs/authentication`; the caller is reloaded on every request, so suspensions apply at once. Customer routes and admin routes are separated by guards; admin roles are `super_admin`, `operator`, `support`.
- **Errors**: `{ statusCode, code, message, recoveryHint? }`.

## Endpoints

Customers: `POST /auth/otp/request|verify`, `POST /auth/email/register|login`, `POST /auth/password/reset[/confirm]`, `GET|PATCH|DELETE /users/me`, `GET /auctions`, `GET /auctions/:id`, `POST /auctions/:id/checkout-bid`, `GET /bids/me`, `GET /payments/receipts/me`, `GET /winners`, `GET /notifications`, `PATCH /notifications/:id/read`, `POST /notifications/read-all`, `POST /devices/fcm-token`, `GET /support/faqs`, `GET|POST /support/tickets`.

Admin (`/admin/...`): auth, dashboard, auctions (create, edit, publish, close, cancel with refunds, admin flash, delete drafts), Super Bid queue and reordering, uploads, users, payments (retry, refund), bids, winners (audit, publish), support replies, FAQs, broadcast notifications, admin accounts, audit log.

Provider webhook: `POST /payments/webhooks/:provider` with `X-Nati-Signature: sha256=<HMAC of the raw body with PAYMENT_WEBHOOK_SECRET>`.
