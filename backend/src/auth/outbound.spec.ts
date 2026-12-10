import { afterEach, describe, expect, it, vi } from 'vitest';
import { OutboundMessages } from './outbound.js';

const originalSmsMode = process.env.SMS_MODE;
const originalSmsApiKey = process.env.SMS_API_KEY;

afterEach(() => {
  vi.restoreAllMocks();
  if (originalSmsMode === undefined) delete process.env.SMS_MODE;
  else process.env.SMS_MODE = originalSmsMode;
  if (originalSmsApiKey === undefined) delete process.env.SMS_API_KEY;
  else process.env.SMS_API_KEY = originalSmsApiKey;
});

describe('OutboundMessages', () => {
  it('sends SMSEthiopia requests using its documented payload and key header', async () => {
    process.env.SMS_MODE = 'smsethiopia';
    process.env.SMS_API_KEY = 'test-api-key';
    const fetch = vi.spyOn(globalThis, 'fetch').mockResolvedValue(
      new Response(JSON.stringify({ sent: true, id: 0 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );

    await new OutboundMessages().sendSms(
      '+251911234567',
      'Your verification code is 123456.',
    );

    expect(fetch).toHaveBeenCalledWith(
      'https://smsethiopia.com/api/sms/send',
      expect.objectContaining({
        method: 'POST',
        headers: { KEY: 'test-api-key', 'Content-Type': 'application/json' },
        body: JSON.stringify({
          msisdn: '251911234567',
          text: 'Your verification code is 123456.',
        }),
        signal: expect.any(AbortSignal),
      }),
    );
  });

  it('fails explicitly when the gateway does not accept the SMS', async () => {
    process.env.SMS_MODE = 'smsethiopia';
    process.env.SMS_API_KEY = 'test-api-key';
    vi.spyOn(globalThis, 'fetch').mockResolvedValue(
      new Response(null, { status: 503 }),
    );

    await expect(
      new OutboundMessages().sendSms('+251911234567', 'OTP'),
    ).rejects.toThrow('HTTP 503');
  });

  it("includes the gateway's reason in the error", async () => {
    process.env.SMS_MODE = 'smsethiopia';
    process.env.SMS_API_KEY = 'test-api-key';
    vi.spyOn(globalThis, 'fetch').mockResolvedValue(
      new Response(JSON.stringify({ error_message: 'Insufficient balance' }), { status: 400 }),
    );

    await expect(
      new OutboundMessages().sendSms('+251911234567', 'OTP'),
    ).rejects.toThrow('HTTP 400: Insufficient balance');
  });

  it('requires an API key in SMSEthiopia mode', async () => {
    process.env.SMS_MODE = 'smsethiopia';
    delete process.env.SMS_API_KEY;

    await expect(
      new OutboundMessages().sendSms('+251911234567', 'OTP'),
    ).rejects.toThrow('SMS_API_KEY is required');
  });
});
