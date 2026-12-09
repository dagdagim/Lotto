import { createHash, createHmac, timingSafeEqual } from 'node:crypto';

/** The endpoint QStash calls back; see LifecycleController. */
export const TICK_PATH = '/v1/internal/lifecycle/tick';

export function tickUrl(): string | null {
  const base = process.env.API_PUBLIC_URL?.trim().replace(/\/+$/, '');
  return base ? `${base}${TICK_PATH}` : null;
}

const stripPadding = (s: string) => s.replace(/=+$/, '');

function safeEqual(a: string, b: string): boolean {
  const x = Buffer.from(a);
  const y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}

/**
 * Checks an `Upstash-Signature` header: an HS256 JWT signed with the current
 * or next signing key, issued by Upstash for `url`, not expired, whose `body`
 * claim is the SHA-256 of the raw request body.
 */
export function verifyQStashSignature(
  signature: string | undefined,
  rawBody: Buffer | string,
  url: string,
  keys: (string | undefined)[] = [process.env.QSTASH_CURRENT_SIGNING_KEY, process.env.QSTASH_NEXT_SIGNING_KEY],
  nowSeconds = Math.floor(Date.now() / 1000),
): boolean {
  if (!signature) return false;
  const parts = signature.split('.');
  if (parts.length !== 3) return false;
  const [header, payload, sig] = parts;

  const signedWithKnownKey = keys.some(
    (key) => key && safeEqual(stripPadding(createHmac('sha256', key).update(`${header}.${payload}`).digest('base64url')), stripPadding(sig)),
  );
  if (!signedWithKnownKey) return false;

  let claims: { iss?: string; sub?: string; exp?: number; nbf?: number; body?: string };
  try {
    claims = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
  } catch {
    return false;
  }
  const skew = 10;
  if (claims.iss !== 'Upstash' || claims.sub !== url) return false;
  if (typeof claims.exp === 'number' && nowSeconds > claims.exp + skew) return false;
  if (typeof claims.nbf === 'number' && nowSeconds < claims.nbf - skew) return false;
  const bodyHash = createHash('sha256').update(rawBody).digest('base64url');
  return typeof claims.body === 'string' && stripPadding(claims.body) === stripPadding(bodyHash);
}
