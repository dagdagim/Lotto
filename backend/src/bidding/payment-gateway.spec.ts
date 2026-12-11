import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { PaymentIntentRow } from '../db/schema.js';
import { localPhone, PaymentGateway } from './payment-gateway.js';

const ENV_KEYS = [
  'PAYMENTS_MODE',
  'CHAPA_SECRET_KEY',
  'MESKELPAY_SECRET_KEY',
  'PAYMENT_PROVIDER_DEFAULT',
  'PAYMENT_PROVIDER_TELEBIRR',
] as const;
const saved: Partial<Record<(typeof ENV_KEYS)[number], string>> = {};

beforeEach(() => {
  for (const key of ENV_KEYS) {
    saved[key] = process.env[key];
    delete process.env[key];
  }
  process.env.PAYMENTS_MODE = 'live';
  process.env.CHAPA_SECRET_KEY = 'CHASECK_TEST-abc';
  process.env.MESKELPAY_SECRET_KEY = 'MSKSECK-abc';
});

afterEach(() => {
  vi.restoreAllMocks();
  for (const key of ENV_KEYS) {
    if (saved[key] === undefined) delete process.env[key];
    else process.env[key] = saved[key];
  }
});

const intent = (overrides: Partial<PaymentIntentRow> = {}): PaymentIntentRow =>
  ({
    id: 'pay_abc-123',
    method: 'telebirr',
    amountMinor: 4000,
    receiptId: 'RCP-2026-90001',
    provider: 'chapa',
    ...overrides,
  }) as PaymentIntentRow;

const reply = (body: unknown, status = 200) =>
  vi.spyOn(globalThis, 'fetch').mockResolvedValue(new Response(JSON.stringify(body), { status }));

describe('PaymentGateway', () => {
  it('opens a Chapa checkout with the intent id as tx_ref', async () => {
    const fetch = reply({ status: 'success', data: { checkout_url: 'https://checkout.chapa.co/x' } });

    const checkout = await new PaymentGateway().startCheckout(
      intent({ provider: null }),
      { firstName: 'Abebe', lastName: 'Kebede', email: null, phoneE164: '+251916466693' },
      { lotCode: 'LOT-2026-100', callbackUrl: 'https://api/cb', returnUrl: 'https://api/ret' },
    );

    expect(checkout).toEqual({ provider: 'chapa', checkoutUrl: 'https://checkout.chapa.co/x' });
    const [url, init] = fetch.mock.calls[0] as [string, RequestInit];
    expect(url).toBe('https://api.chapa.co/v1/transaction/initialize');
    expect(init.headers).toMatchObject({ Authorization: 'Bearer CHASECK_TEST-abc' });
    expect(JSON.parse(init.body as string)).toMatchObject({
      amount: '40.00',
      currency: 'ETB',
      tx_ref: 'pay_abc-123',
      phone_number: '0916466693',
      callback_url: 'https://api/cb',
      return_url: 'https://api/ret',
      customization: { title: 'Nati Lotto', description: 'Tickets for LOT-2026-100' },
    });
  });

  it('retries without the email when the provider rejects it', async () => {
    const fetch = vi
      .spyOn(globalThis, 'fetch')
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ message: { email: ['The email field must be a valid email address.'] } }), { status: 400 }),
      )
      .mockResolvedValueOnce(new Response(JSON.stringify({ status: 'success', data: { checkout_url: 'https://c/x' } })));

    await new PaymentGateway().startCheckout(
      intent(),
      { firstName: 'A', lastName: 'B', email: 'a@example.et', phoneE164: null },
      { lotCode: 'LOT-1', callbackUrl: 'https://cb', returnUrl: 'https://ret' },
    );

    expect(fetch).toHaveBeenCalledTimes(2);
    expect(JSON.parse((fetch.mock.calls[1] as [string, RequestInit])[1].body as string)).not.toHaveProperty('email');
  });

  it('routes a method to the provider configured for it', () => {
    process.env.PAYMENT_PROVIDER_TELEBIRR = 'meskelpay';
    const gateway = new PaymentGateway();
    expect(gateway.providerFor('telebirr')).toBe('meskelpay');
    expect(gateway.providerFor('bank_card')).toBe('chapa');
  });

  it('counts a successful ETB payment of the full amount as paid', async () => {
    reply({ status: 'success', data: { status: 'success', amount: '40.00', currency: 'ETB', reference: 'APqDvYw1okk2' } });
    await expect(new PaymentGateway().verify(intent())).resolves.toEqual({
      status: 'paid',
      providerReference: 'APqDvYw1okk2',
    });
  });

  it('accepts MeskelPay paying a few santim more than asked', async () => {
    const fetch = reply({ status: 'success', data: { status: 'success', amount: 40.37, currency: 'ETB' } });
    const result = await new PaymentGateway().verify(intent({ provider: 'meskelpay' }));
    expect(result.status).toBe('paid');
    expect((fetch.mock.calls[0] as [string])[0]).toBe('https://www.meskelpay.et/api/v1/transaction/verify/pay_abc-123');
  });

  it('refuses a success that paid less than the intent', async () => {
    reply({ status: 'success', data: { status: 'success', amount: '1.00', currency: 'ETB' } });
    await expect(new PaymentGateway().verify(intent())).resolves.toMatchObject({ status: 'failed' });
  });

  it('keeps waiting while the provider has no final answer', async () => {
    reply({ message: 'Invalid transaction reference', status: 'failed', data: null }, 400);
    await expect(new PaymentGateway().verify(intent())).resolves.toEqual({ status: 'pending' });
  });

  it('reports a failed payment', async () => {
    reply({ status: 'success', data: { status: 'failed', amount: '40.00', currency: 'ETB' } });
    await expect(new PaymentGateway().verify(intent())).resolves.toMatchObject({ status: 'failed' });
  });

  it('formats Ethiopian numbers the way Chapa wants', () => {
    expect(localPhone('+251916466693')).toBe('0916466693');
    expect(localPhone('+251712345678')).toBe('0712345678');
    expect(localPhone(null)).toBeUndefined();
  });
});

describe('isTestMode', () => {
  it('flags methods served by Chapa while it holds a test key', () => {
    const gateway = new PaymentGateway();
    expect(gateway.isTestMode('chapa')).toBe(true);
    expect(gateway.isTestMode('bank_card')).toBe(true);
    process.env.CHAPA_SECRET_KEY = 'CHASECK-live-key';
    expect(gateway.isTestMode('chapa')).toBe(false);
  });

  it('does not flag a method routed to MeskelPay', () => {
    process.env.PAYMENT_PROVIDER_TELEBIRR = 'meskelpay';
    expect(new PaymentGateway().isTestMode('telebirr')).toBe(false);
  });
});
