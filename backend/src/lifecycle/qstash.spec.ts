import { createHash, createHmac } from 'node:crypto';
import { verifyQStashSignature } from './qstash.js';
import { WakeupScheduler } from './wakeup-scheduler.js';

const URL = 'https://api.example.com/v1/internal/lifecycle/tick';
const NOW = 1_800_000_000;

function sign(key: string, claims: Record<string, unknown>): string {
  const enc = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const head = `${enc({ alg: 'HS256', typ: 'JWT' })}.${enc(claims)}`;
  return `${head}.${createHmac('sha256', key).update(head).digest('base64url')}`;
}

const bodyHash = (body: string) => createHash('sha256').update(body).digest('base64url');
const claims = (body: string, extra: Record<string, unknown> = {}) => ({
  iss: 'Upstash',
  sub: URL,
  nbf: NOW - 5,
  exp: NOW + 300,
  body: bodyHash(body),
  ...extra,
});

describe('verifyQStashSignature', () => {
  const body = '{"lotId":"auc_1"}';

  it('accepts a token signed with the current or the next key', () => {
    expect(verifyQStashSignature(sign('current', claims(body)), body, URL, ['current', 'next'], NOW)).toBe(true);
    expect(verifyQStashSignature(sign('next', claims(body)), body, URL, ['current', 'next'], NOW)).toBe(true);
  });

  it('rejects other keys, other URLs, changed bodies and expired tokens', () => {
    expect(verifyQStashSignature(sign('attacker', claims(body)), body, URL, ['current', 'next'], NOW)).toBe(false);
    expect(verifyQStashSignature(sign('current', claims(body, { sub: 'https://evil.example/tick' })), body, URL, ['current'], NOW)).toBe(false);
    expect(verifyQStashSignature(sign('current', claims(body)), '{"lotId":"auc_2"}', URL, ['current'], NOW)).toBe(false);
    expect(verifyQStashSignature(sign('current', claims(body, { exp: NOW - 60 })), body, URL, ['current'], NOW)).toBe(false);
    expect(verifyQStashSignature(undefined, body, URL, ['current'], NOW)).toBe(false);
    expect(verifyQStashSignature(sign('current', claims(body)), body, URL, [undefined, undefined], NOW)).toBe(false);
  });
});

describe('WakeupScheduler.wakeupsFor', () => {
  const H = 3600_000;
  const now = Date.UTC(2026, 11, 10, 8);

  it('books the opening, every reminder and the moment after closing', () => {
    const lot = { id: 'auc_1', status: 'upcoming' as const, opensAt: new Date(now + H), closesAt: new Date(now + 3 * 24 * H) };
    const closes = lot.closesAt.getTime();
    expect(WakeupScheduler.wakeupsFor(lot, now)).toEqual([
      now + H,
      closes - 48 * H,
      closes - 24 * H,
      closes - 10 * H,
      closes - H,
      closes - 30_000,
      closes + 1_000,
    ]);
  });

  it('skips moments already past and beyond the 7-day limit, and lots not public', () => {
    const soon = { id: 'auc_2', status: 'live' as const, opensAt: new Date(now - H), closesAt: new Date(now + 2 * H) };
    expect(WakeupScheduler.wakeupsFor(soon, now)).toEqual([soon.closesAt.getTime() - H, soon.closesAt.getTime() - 30_000, soon.closesAt.getTime() + 1_000]);
    const far = { id: 'auc_3', status: 'live' as const, opensAt: new Date(now), closesAt: new Date(now + 8 * 24 * H) };
    expect(WakeupScheduler.wakeupsFor(far, now)).toEqual([far.closesAt.getTime() - 48 * H]);
    expect(WakeupScheduler.wakeupsFor({ ...soon, status: 'draft' as const }, now)).toEqual([]);
  });
});
