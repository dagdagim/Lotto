import { Injectable, Logger } from '@nestjs/common';
import type { PaymentIntentRow } from '../db/schema.js';

export type SandboxOutcome = 'success' | 'declined' | 'reconciliation';

export type ChargeResult =
  | { status: 'verified'; providerReference: string }
  | { status: 'declined'; reason: string }
  /** Money captured, but confirmation arrived too late to issue the ticket now. */
  | { status: 'needs_reconciliation'; providerReference: string };

/** A hosted checkout the member must complete on the provider's page. */
export type HostedCheckout = { provider: ProviderName; checkoutUrl: string };

export type VerifyResult =
  | { status: 'paid'; providerReference: string }
  | { status: 'pending' }
  | { status: 'failed'; reason: string };

export type ProviderName = 'chapa' | 'meskelpay';

export type Payer = { firstName: string; lastName: string; email: string | null; phoneE164: string | null };

const PREFIX: Record<PaymentIntentRow['method'], string> = {
  telebirr: 'TELEBIRR',
  cbe_birr: 'CBEBIRR',
  chapa: 'CHAPA',
  bank_card: 'CARD',
  wallet: 'WALLET',
};

/**
 * Chapa and MeskelPay share one API shape (MeskelPay documents itself as
 * "Chapa-compatible"): `POST {base}/transaction/initialize` returns
 * `data.checkout_url`, `GET {base}/transaction/verify/{tx_ref}` returns
 * `data.status`. Both take the secret key as a Bearer token.
 */
const PROVIDERS: Record<ProviderName, { baseUrl: () => string; secretKey: () => string | undefined }> = {
  chapa: {
    baseUrl: () => process.env.CHAPA_BASE_URL ?? 'https://api.chapa.co/v1',
    secretKey: () => process.env.CHAPA_SECRET_KEY,
  },
  meskelpay: {
    baseUrl: () => process.env.MESKELPAY_BASE_URL ?? 'https://www.meskelpay.et/api/v1',
    secretKey: () => process.env.MESKELPAY_SECRET_KEY,
  },
};

export function isProviderName(value: string): value is ProviderName {
  return value === 'chapa' || value === 'meskelpay';
}

/** Chapa wants a 10-digit local number (09xxxxxxxx / 07xxxxxxxx). */
export function localPhone(phoneE164: string | null): string | undefined {
  const match = /^\+?251([79]\d{8})$/.exec(phoneE164 ?? '');
  return match ? `0${match[1]}` : undefined;
}

/** Amounts in provider replies come as numbers or strings ("400.00"). */
function amountOf(value: unknown): number {
  const n = typeof value === 'number' ? value : Number.parseFloat(String(value ?? ''));
  return Number.isFinite(n) ? n : Number.NaN;
}

/**
 * Talks to the payment providers.
 *
 * - `PAYMENTS_MODE=sandbox` (default): the built-in sandbox confirms every
 *   charge synchronously (or simulates a decline / reconciliation case).
 * - `PAYMENTS_MODE=live`: each checkout opens a hosted payment page on Chapa
 *   or MeskelPay. The member pays there; the ticket is issued once the
 *   provider's verify endpoint reports the payment as successful (checked on
 *   the provider's webhook/callback, the return page, and the app's polling).
 *
 * Which provider serves a payment method: `PAYMENT_PROVIDER_<METHOD>`
 * (e.g. PAYMENT_PROVIDER_TELEBIRR=meskelpay), else `PAYMENT_PROVIDER_DEFAULT`,
 * else chapa.
 */
@Injectable()
export class PaymentGateway {
  private readonly logger = new Logger(PaymentGateway.name);

  get isSandbox(): boolean {
    return (process.env.PAYMENTS_MODE ?? 'sandbox') === 'sandbox';
  }

  providerFor(method: PaymentIntentRow['method']): ProviderName {
    const configured =
      process.env[`PAYMENT_PROVIDER_${method.toUpperCase()}`] ?? process.env.PAYMENT_PROVIDER_DEFAULT ?? 'chapa';
    if (!isProviderName(configured)) throw new Error(`Unknown payment provider "${configured}" for ${method}`);
    return configured;
  }

  /** True when the provider for this method holds test keys (Chapa: CHASECK_TEST-...). */
  isTestMode(method: PaymentIntentRow['method']): boolean {
    const provider = this.providerFor(method);
    const key = PROVIDERS[provider].secretKey() ?? '';
    return provider === 'chapa' && /^CHASECK_TEST/i.test(key);
  }

  /** Sandbox only: settles the charge on the spot. */
  async charge(intent: PaymentIntentRow, outcome: SandboxOutcome = 'success'): Promise<ChargeResult> {
    if (!this.isSandbox) throw new Error('charge() is sandbox-only; live payments use startCheckout()');
    const providerReference = `${PREFIX[intent.method]}-${intent.receiptId.split('-').pop()}`;
    this.logger.log(`[Payment sandbox] ${intent.method} ${intent.amountMinor / 100} ETB for ${intent.id}: ${outcome}`);
    if (outcome === 'declined') return { status: 'declined', reason: 'Sandbox: provider declined the request' };
    if (outcome === 'reconciliation') return { status: 'needs_reconciliation', providerReference };
    return { status: 'verified', providerReference };
  }

  /**
   * Opens a hosted checkout. `tx_ref` is the intent id, so every provider
   * callback maps straight back to the intent.
   */
  async startCheckout(
    intent: PaymentIntentRow,
    payer: Payer,
    opts: { lotCode: string; callbackUrl: string; returnUrl: string },
  ): Promise<HostedCheckout> {
    const provider = this.providerFor(intent.method);
    const phone = localPhone(payer.phoneE164);
    const body = {
      amount: (intent.amountMinor / 100).toFixed(2),
      currency: 'ETB',
      tx_ref: intent.id,
      first_name: payer.firstName,
      last_name: payer.lastName,
      ...(payer.email ? { email: payer.email } : {}),
      ...(phone ? { phone_number: phone } : {}),
      callback_url: opts.callbackUrl,
      return_url: opts.returnUrl,
      // Chapa allows only letters, digits, spaces, hyphens, underscores and dots here.
      customization: { title: 'Nati Lotto', description: `Tickets for ${opts.lotCode}`.replace(/[^\w .-]/g, '') },
      meta: { receipt: intent.receiptId, hide_receipt: 'true' },
    };
    let json: Record<string, unknown>;
    try {
      json = await this.request(provider, '/transaction/initialize', { method: 'POST', body: JSON.stringify(body) });
    } catch (error) {
      // Email is optional, but Chapa rejects addresses it can't validate
      // (e.g. unknown domains): try once more without it.
      if (!body.email || !/email/i.test((error as Error).message)) throw error;
      const { email: _dropped, ...withoutEmail } = body;
      json = await this.request(provider, '/transaction/initialize', { method: 'POST', body: JSON.stringify(withoutEmail) });
    }
    const checkoutUrl = (json.data as { checkout_url?: unknown } | undefined)?.checkout_url;
    if (json.status !== 'success' || typeof checkoutUrl !== 'string') {
      throw new Error(`${provider} did not open a checkout: ${String(json.message ?? 'no checkout_url').slice(0, 200)}`);
    }
    return { provider, checkoutUrl };
  }

  /**
   * Asks the provider whether the intent was paid. A payment counts only when
   * the provider reports success in ETB for at least the intent's amount;
   * MeskelPay may add up to 0.99 Birr of matching tag on top.
   */
  async verify(intent: PaymentIntentRow): Promise<VerifyResult> {
    const provider = intent.provider && isProviderName(intent.provider) ? intent.provider : this.providerFor(intent.method);
    let json: Record<string, unknown>;
    try {
      json = await this.request(provider, `/transaction/verify/${encodeURIComponent(intent.id)}`, { method: 'GET' });
    } catch (error) {
      // Not found yet / transient: the member may still be on the payment page.
      this.logger.warn(`${provider} verify for ${intent.id}: ${(error as Error).message}`);
      return { status: 'pending' };
    }
    const data = (json.data ?? {}) as Record<string, unknown>;
    const status = String(data.status ?? '').toLowerCase();
    if (status === 'success' || status === 'paid') {
      const paid = amountOf(data.amount);
      const currency = String(data.currency ?? 'ETB').toUpperCase();
      if (currency !== 'ETB' || !(paid + 0.001 >= intent.amountMinor / 100)) {
        this.logger.error(`${provider} reported ${paid} ${currency} for ${intent.id}, expected ${intent.amountMinor / 100} ETB`);
        return { status: 'failed', reason: `Paid amount ${paid} ${currency} does not match ${intent.amountMinor / 100} ETB` };
      }
      const reference = data.reference ?? data.ref_id ?? data.tx_ref ?? intent.id;
      return { status: 'paid', providerReference: String(reference) };
    }
    if (['failed', 'cancelled', 'canceled', 'reversed', 'refunded', 'expired'].includes(status)) {
      return { status: 'failed', reason: `${provider} reported the payment as ${status}` };
    }
    return { status: 'pending' };
  }

  private async request(provider: ProviderName, path: string, init: { method: string; body?: string }) {
    const key = PROVIDERS[provider].secretKey();
    if (!key) throw new Error(`${provider.toUpperCase()}_SECRET_KEY is not set`);
    const response = await fetch(`${PROVIDERS[provider].baseUrl().replace(/\/+$/, '')}${path}`, {
      method: init.method,
      headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
      body: init.body,
      signal: AbortSignal.timeout(15_000),
    });
    const text = await response.text();
    let json: Record<string, unknown> = {};
    try {
      json = JSON.parse(text) as Record<string, unknown>;
    } catch {
      // Reported below.
    }
    if (!response.ok) {
      const message = typeof json.message === 'string' ? json.message : JSON.stringify(json.message ?? text.slice(0, 200));
      throw new Error(`${provider} HTTP ${response.status}: ${message}`);
    }
    return json;
  }
}
