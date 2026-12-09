# Nati Lotto Admin

Next.js 16 operations console for the Nati Lotto API.

```bash
cp .env.example .env.local   # NATI_API_URL=http://127.0.0.1:4100
npm install
npm run dev -- -p 3001
```

Sign in with an admin account (the seed creates `ADMIN_EMAIL` / `ADMIN_PASSWORD` from `backend/.env`).

- The API token is kept in an httpOnly cookie and only ever used server-side; the browser never sees it. `src/proxy.ts` redirects signed-out visitors, and the API checks the token on every call.
- Pages are Server Components that read the API per request; every change goes through a Server Action in `actions.ts` / `content-actions.ts`, then revalidates the page.
- `/uploads/*` is rewritten to the API so product photos load from the same origin.
