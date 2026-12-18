import { createHmac, timingSafeEqual } from 'node:crypto';

/** How long a Mini App launch stays valid for signing in. */
export const INIT_DATA_MAX_AGE_SECONDS = 24 * 60 * 60;

export type TelegramUser = {
  id: number;
  firstName: string;
  lastName?: string;
  username?: string;
};

/**
 * Checks a Telegram Mini App's `initData` against the bot token, as Telegram
 * specifies: the data-check string (every field but `hash`, sorted, as
 * key=value lines) signed with HMAC-SHA256 keyed by HMAC-SHA256("WebAppData",
 * bot token). Returns the Telegram user, or null when it is forged, stale or
 * has no user.
 * https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
 */
export function verifyInitData(
  initData: string,
  botToken: string,
  now = Date.now(),
  maxAgeSeconds = INIT_DATA_MAX_AGE_SECONDS,
): TelegramUser | null {
  if (!initData || !botToken) return null;
  const params = new URLSearchParams(initData);
  const hash = params.get('hash');
  if (!hash || !/^[0-9a-f]{64}$/.test(hash)) return null;
  params.delete('hash');
  const dataCheckString = [...params.entries()]
    .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
    .map(([k, v]) => `${k}=${v}`)
    .join('\n');
  const secret = createHmac('sha256', 'WebAppData').update(botToken).digest();
  const expected = createHmac('sha256', secret)
    .update(dataCheckString)
    .digest();
  if (!timingSafeEqual(expected, Buffer.from(hash, 'hex'))) return null;

  const authDate = Number(params.get('auth_date'));
  if (!Number.isFinite(authDate) || now / 1000 - authDate > maxAgeSeconds)
    return null;

  try {
    const raw = JSON.parse(params.get('user') ?? '') as {
      id?: unknown;
      first_name?: unknown;
      last_name?: unknown;
      username?: unknown;
    };
    if (typeof raw.id !== 'number' || !Number.isSafeInteger(raw.id))
      return null;
    return {
      id: raw.id,
      firstName: typeof raw.first_name === 'string' ? raw.first_name : '',
      lastName: typeof raw.last_name === 'string' ? raw.last_name : undefined,
      username: typeof raw.username === 'string' ? raw.username : undefined,
    };
  } catch {
    return null;
  }
}
