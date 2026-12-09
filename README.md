# Nati Lotto

Lowest-unique-bid auctions for Ethiopia: members buy a 50 ETB ticket, pick a bid from 0.01 to 99.99 ETB, and the lowest amount nobody else chose wins the lot.

| Folder | What it is | Stack |
| --- | --- | --- |
| `/` (`lib/`) | Customer app (Android, iOS, web, Windows) | Flutter, Riverpod |
| `backend/` | REST API, settlement scheduler, Super Bid queue | NestJS 12, Drizzle ORM, PostgreSQL |
| `admin/` | Operations console | Next.js 16 (App Router, Server Actions), Tailwind 4 |

```
Flutter app ──HTTPS──▶ backend /v1 ◀──server-side── admin (Next.js)
                          │
                      PostgreSQL
```

## Run everything locally

Prerequisites: Node 20+, Flutter 3.35+, PostgreSQL 15+ with an empty database.

**1. API** (port 4100)

```bash
cd backend
cp .env.example .env        # then set DATABASE_URL, JWT_SECRET, ADMIN_PASSWORD …
npm install
npm run db:seed -- --reset  # migrates and loads demo data
npm run start:dev
```

**2. Admin console** (port 3001)

```bash
cd admin
npm install
npm run dev -- -p 3001      # sign in with ADMIN_EMAIL / ADMIN_PASSWORD from backend/.env
```

**3. App against the API**

```bash
flutter run -d chrome        # or an Android emulator, Windows, iOS simulator
```

Debug builds use the API on this computer by default: `http://10.0.2.2:4100/v1`
from the Android emulator, `http://localhost:4100/v1` everywhere else. While the
app is open it re-reads the catalogue every 15 seconds and whenever it returns
to the foreground, so lots the admin publishes appear without a restart.

```bash
# A physical phone on the same Wi-Fi: use this computer's LAN address
flutter run --dart-define=NATI_API_BASE_URL=http://192.168.1.20:4100/v1
# Release builds need the production URL
flutter build apk --dart-define=NATI_API_BASE_URL=https://api.example.com/v1
# No server: built-in demo data
flutter run --dart-define=NATI_DEMO_MODE=true
```

Demo member: `dawit.tadesse@example.et` / `DemoUser123` (also used by "Quick Demo Preview"). Phone sign-in works for any Ethiopian number; in sandbox mode the code is printed in the API log and the Flutter debug console.

## What is real and what is sandboxed

Everything runs against PostgreSQL: accounts, OTP challenges, auctions, payment intents, tickets, bids, settlement, winners, notifications, support and the admin audit log.

Two integrations need merchant credentials and run in clearly labelled sandbox modes until they are configured:

- **Payments** (`PAYMENTS_MODE=sandbox`): the server verifies every charge itself. Real Telebirr / CBE Birr / Chapa integrations replace `PaymentGateway.charge()` and confirm through the signed webhook `POST /v1/payments/webhooks/:provider`.
- **SMS and email** (`SMS_MODE=console`, `EMAIL_MODE=console`): OTP codes and reset tokens go to the server log. Plug a gateway into `OutboundMessages`.

Google sign-in answers `501 GOOGLE_NOT_CONFIGURED` until a Google client is set up.

## Tests

```bash
flutter test                                   # app, demo mode
NATI_API_TEST_URL=http://127.0.0.1:4100/v1 flutter test test/integration   # app against a live API
cd backend && npm test                         # API unit tests
cd admin && npm run build                      # type-check and build the console
```

The API contract the app relies on is in [docs/BACKEND_INTEGRATION.md](docs/BACKEND_INTEGRATION.md).
