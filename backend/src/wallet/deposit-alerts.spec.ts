import { DepositAlerts, type DepositAlert } from './deposit-alerts.js';

const alert: DepositAlert = {
  depositId: 'dep_123',
  channel: 'telebirr',
  amountEtb: 1500,
  transactionId: 'CK<91>X',
  memberName: 'Abebe & Sons',
  memberPhone: '+251911000000',
};

describe('DepositAlerts', () => {
  const fetchMock = vi.fn<typeof fetch>();

  beforeEach(() => {
    fetchMock.mockReset();
    vi.stubGlobal('fetch', fetchMock);
    process.env.TELEGRAM_BOT_TOKEN = '123:secret';
    process.env.TELEGRAM_ADMIN_CHAT_ID = '-1001';
    delete process.env.ADMIN_WEB_URL;
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    delete process.env.TELEGRAM_BOT_TOKEN;
    delete process.env.TELEGRAM_ADMIN_CHAT_ID;
  });

  it('does nothing until the bot is configured', async () => {
    delete process.env.TELEGRAM_ADMIN_CHAT_ID;
    const alerts = new DepositAlerts();
    expect(alerts.enabled).toBe(false);
    expect(await alerts.send(alert)).toBe(false);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('sends a text message with an escaped caption and a review button', async () => {
    fetchMock.mockResolvedValue(new Response('{"ok":true}', { status: 200 }));
    expect(await new DepositAlerts().send(alert)).toBe(true);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe('https://api.telegram.org/bot123:secret/sendMessage');
    const body = JSON.parse(init!.body as string);
    expect(body.chat_id).toBe('-1001');
    expect(body.parse_mode).toBe('HTML');
    expect(body.text).toContain('1,500.00 ETB');
    expect(body.text).toContain('Abebe &amp; Sons · +251911000000');
    expect(body.text).toContain('<code>CK&lt;91&gt;X</code>');
    expect(body.text).toContain('Via Telebirr');
    expect(body.reply_markup.inline_keyboard[0][0].url).toBe(
      'https://natilottoadmin.pro.et/deposits?status=pending',
    );
  });

  it('sends the screenshot as a photo', async () => {
    process.env.ADMIN_WEB_URL = 'https://admin.example.et/';
    fetchMock.mockResolvedValue(new Response('{"ok":true}', { status: 200 }));
    const sent = await new DepositAlerts().send({
      ...alert,
      transactionId: null,
      screenshot: { data: Buffer.from([1, 2, 3]), mime: 'image/png' },
    });
    expect(sent).toBe(true);
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe('https://api.telegram.org/bot123:secret/sendPhoto');
    const form = init!.body as FormData;
    expect(form.get('caption')).toContain('screenshot only');
    expect(
      JSON.parse(form.get('reply_markup') as string).inline_keyboard[0][0].url,
    ).toBe('https://admin.example.et/deposits?status=pending');
    const photo = form.get('photo') as File;
    expect(photo.name).toBe('dep_123.png');
    expect(photo.size).toBe(3);
  });

  it('swallows refusals and network errors', async () => {
    fetchMock.mockResolvedValueOnce(
      new Response('{"ok":false,"description":"chat not found"}', {
        status: 400,
      }),
    );
    expect(await new DepositAlerts().send(alert)).toBe(false);
    fetchMock.mockRejectedValueOnce(new TypeError('fetch failed'));
    expect(await new DepositAlerts().send(alert)).toBe(false);
  });
});
