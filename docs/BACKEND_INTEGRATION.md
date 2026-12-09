# Nati Lotto — Backend Integration & Security Contract

This document defines the production backend integration requirements for the Nati Lotto Flutter customer application. In local development (`NATI_DEMO_MODE=true` or when `NATI_API_BASE_URL` is unset), the app runs against clearly labeled demo repositories that mirror these exact contracts.

---

## 1. Environment Configuration (`--dart-define`)

Never store Supabase service-role keys, payment gateway secrets, or webhook signing secrets inside the Flutter bundle. Pass public client configuration only at build time:

```bash
flutter run \
  --dart-define=NATI_ENV=production \
  --dart-define=NATI_DEMO_MODE=false \
  --dart-define=NATI_API_BASE_URL=https://api.natilotto.et/v1 \
  --dart-define=NATI_SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=NATI_SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY
```

---

## 2. Non-Negotiable Privacy & Security Boundaries

1. **NO Pre-Submission Availability Endpoint:**
   - Do **not** expose any endpoint like `GET /auctions/:id/check-bid?amount=1.35` or `GET /auctions/:id/distribution`.
   - The mobile app must never know whether a bid amount is unique or duplicated until **after** payment verification + ticket issuance + bid acceptance completes in a single server database transaction.
2. **Exact Monetary Arithmetic:**
   - Flutter represents bids via `BidAmount` backed by integer minor units (`1..9999`), serialized as exact strings (`"0.01"`..`"99.99"`).
   - PostgreSQL stores `bid_amount NUMERIC(4,2) NOT NULL CHECK (bid_amount >= 0.01 AND bid_amount <= 99.99)`.
   - Ticket prices (`50.00 ETB`) are enforced authoritatively on the server—client totals are strictly presentational.
3. **Server-Side Payment Verification & Idempotency:**
   - Every checkout request sends an `Idempotency-Key` header.
   - Client-side payment SDK return callbacks are treated strictly as UI signals; ticket issuance occurs **only** after backend webhook signature verification or server-to-server provider query (`Telebirr`, `CBE Birr`, `Chapa`, card processor).
   - Failed or timed-out post-payment steps route into a reconciliation queue (`RECONCILIATION_PENDING`) that retries ticket issuance idempotently or issues an automatic refund.

---

## 3. NestJS REST API Endpoints Required

### Authentication
- `POST /auth/otp/request` — Request SMS OTP for Ethiopian `+251` E.164 number.
- `POST /auth/otp/verify` — Verify OTP and issue Supabase/JWT session.
- `POST /auth/email/login` / `POST /auth/email/register` / `POST /auth/password/reset`
- `DELETE /users/me` — Account deletion request (soft delete / anonymize after active auction settlement).

OTP SMS can be sent through SMSEthiopia by setting `SMS_MODE=smsethiopia` and
providing `SMS_API_KEY` in the backend environment. The backend posts the
normalized number and OTP text to `https://smsethiopia.com/api/sms/send` using
the provider's `KEY` header. Keep the API key out of source control; see the
[SMSEthiopia API documentation](https://smsethiopia.com/#/landing/docs).

### Auctions (Public Approved Fields Only)
- `GET /auctions?status=live|upcoming|completed&category=&sort=&q=` — Returns auction metadata, retail value, fixed ticket price (`50 ETB`), server `opensAt`/`closesAt` timestamps, and approved aggregate counts (`totalTicketsIssued`, `uniqueParticipantsCount`).
- `GET /auctions/:id` — Single auction detail + specs + warranty + approved rules.

### Bidding & Payment (Transactional)
- `POST /auctions/:id/checkout-bid`
  - Headers: `Authorization: Bearer <jwt>`, `Idempotency-Key: <uuid>`
  - Body: `{ "bidAmount": "1.35", "paymentMethod": "telebirr" }`
  - Flow: Server creates a payment intent -> verifies payment -> inside a row-locked transaction validates the live auction, issues 1 ticket, records 1 bid entry, updates matching bids, and emits notifications.
  - Response: `{ ticketReference, receiptId, paymentReference, bidAmount, status: "CURRENTLY_UNIQUE" | "DUPLICATE", verifiedAt }`.
- `POST /auctions/:id/checkout-bids`
  - Headers: `Authorization: Bearer <jwt>`, `Idempotency-Key: <uuid>`
  - Body: `{ "bidAmounts": ["1.35", "7.77"], "paymentMethod": "telebirr" }` (2–10 distinct amounts; each amount must be from `0.01` to `99.99` ETB).
  - Flow: One payment intent charges the ticket price multiplied by the number of bids. After payment verification, one row-locked transaction issues all tickets and records all bid entries; either all tickets are issued or none are.
  - Response: `{ bids: [...], receiptId, paymentReference, totalPaidEtb, verifiedAt, idempotencyKey }`. Each bid includes its own ticket reference and post-payment uniqueness status; the order shares one receipt.
- `GET /bids/me?filter=all|unique|duplicate|completed` — Authenticated user's own bids only.
- `GET /payments/receipts/me` — Authenticated user's payment receipts & reconciliation states.

### Winners, Notifications & Support
- `GET /winners` — Completed, audited lots with winning bid amount and winner label **only** when `winner_public_consent = true`. Never returns competitor bid lists.
- `GET /notifications` / `PATCH /notifications/:id/read` / `POST /notifications/read-all`
- `POST /devices/fcm-token` — Register Firebase Cloud Messaging token.
- `GET /support/faqs`, `GET /support/tickets`, `POST /support/tickets`

---

## 4. Supabase PostgreSQL & RLS Requirements

- Enable Row-Level Security (RLS) on `profiles`, `payment_intents`, `tickets`, `bid_entries`, `notifications`, and `support_tickets`:
  - `auth.uid() = user_id` for reads on user-owned bids, tickets, receipts, and notifications.
  - Direct client `INSERT`/`UPDATE` on `tickets`, `payment_intents`, and `bid_entries` is **denied** (`REVOKE` / RLS false)—mutations happen exclusively via authenticated NestJS backend using service credentials.
- **Supabase Realtime:**
  - Subscribe only to `auctions` (approved status & aggregate counts) and `bid_entries` filtered by `user_id = eq.<auth.uid()>` so users see live `CURRENTLY UNIQUE -> DUPLICATE` updates on their own tickets without exposing anyone else's bids.
