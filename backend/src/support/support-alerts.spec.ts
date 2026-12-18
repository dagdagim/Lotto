import { afterEach, describe, expect, it, vi } from 'vitest';
import { SupportAlerts, type SupportAlert } from './support-alerts.js';

const alert = (over: Partial<SupportAlert> = {}): SupportAlert => ({
  kind: 'new_ticket',
  code: 'SUP-2026-7',
  subject: 'Top-up missing',
  category: 'payment_issue',
  body: 'I paid <100> ETB & nothing arrived',
  memberName: 'Abebe Kebede',
  memberPhone: '+251911223344',
  ...over,
});

describe('SupportAlerts', () => {
  const alerts = new SupportAlerts();

  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
  });

  it('describes a new request with the member and escapes their text', () => {
    const text = alerts.message(alert());
    expect(text).toContain('New support request SUP-2026-7');
    expect(text).toContain('Abebe Kebede · +251911223344');
    expect(text).toContain('Payment · <i>Top-up missing</i>');
    expect(text).toContain('I paid &lt;100&gt; ETB &amp; nothing arrived');
  });

  it('marks a member reply and shortens long messages', () => {
    const text = alerts.message(
      alert({ kind: 'member_reply', body: 'x'.repeat(2000) }),
    );
    expect(text).toContain('Member replied on SUP-2026-7');
    expect(text).toMatch(/x{699}…$/);
  });

  it('links the button to the conversation in the admin', async () => {
    vi.stubEnv('TELEGRAM_BOT_TOKEN', 'test-token');
    vi.stubEnv('TELEGRAM_ADMIN_CHAT_ID', '-100');
    vi.stubEnv('ADMIN_WEB_URL', 'https://nati-lotto-admin.vercel.app/');
    const fetchMock = vi
      .fn()
      .mockResolvedValue(new Response('{}', { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);

    await expect(alerts.send(alert())).resolves.toBe(true);
    const body = JSON.parse(fetchMock.mock.calls[0][1].body as string);
    expect(body.reply_markup.inline_keyboard[0][0].url).toBe(
      'https://nati-lotto-admin.vercel.app/support?q=SUP-2026-7',
    );
  });

  it('does nothing without the Telegram settings', async () => {
    vi.stubEnv('TELEGRAM_BOT_TOKEN', '');
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
    await expect(alerts.send(alert())).resolves.toBe(false);
    expect(fetchMock).not.toHaveBeenCalled();
  });
});
