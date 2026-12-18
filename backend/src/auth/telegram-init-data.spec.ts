import { createHmac } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { verifyInitData } from './telegram-init-data.js';

const TOKEN = '123456:TEST-token';
const NOW = 1_800_000_000_000;

/** Signs fields the way Telegram does. */
function initData(fields: Record<string, string>, token = TOKEN): string {
  const check = Object.keys(fields)
    .sort()
    .map((k) => `${k}=${fields[k]}`)
    .join('\n');
  const secret = createHmac('sha256', 'WebAppData').update(token).digest();
  const hash = createHmac('sha256', secret).update(check).digest('hex');
  return new URLSearchParams({ ...fields, hash }).toString();
}

const user = JSON.stringify({
  id: 987654321,
  first_name: 'Abebe',
  username: 'abebe_k',
});
const fresh = { auth_date: String(NOW / 1000 - 60), query_id: 'AAH', user };

describe('verifyInitData', () => {
  it('accepts a genuine launch and returns the Telegram user', () => {
    expect(verifyInitData(initData(fresh), TOKEN, NOW)).toEqual({
      id: 987654321,
      firstName: 'Abebe',
      lastName: undefined,
      username: 'abebe_k',
    });
  });

  it('rejects data signed with another bot token', () => {
    expect(verifyInitData(initData(fresh, '999:other'), TOKEN, NOW)).toBeNull();
  });

  it('rejects a changed field', () => {
    const forged = initData(fresh).replace('987654321', '111111111');
    expect(verifyInitData(forged, TOKEN, NOW)).toBeNull();
  });

  it('rejects a launch older than a day', () => {
    const old = { ...fresh, auth_date: String(NOW / 1000 - 2 * 24 * 3600) };
    expect(verifyInitData(initData(old), TOKEN, NOW)).toBeNull();
  });

  it('rejects missing or malformed hashes and missing users', () => {
    expect(verifyInitData('', TOKEN, NOW)).toBeNull();
    expect(verifyInitData('auth_date=1&hash=zz', TOKEN, NOW)).toBeNull();
    expect(
      verifyInitData(initData({ auth_date: fresh.auth_date }), TOKEN, NOW),
    ).toBeNull();
  });
});
