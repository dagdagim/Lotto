import { Body, Controller, Get, Header, Headers, HttpCode, HttpStatus, Param, Post, Query, Req, type RawBodyRequest } from '@nestjs/common';
import { SkipThrottle } from '@nestjs/throttler';
import { CurrentUser, Public } from '@nestjs/authentication';
import type { Request } from 'express';
import { createHmac, timingSafeEqual } from 'node:crypto';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { snake } from '../common/dto.js';
import { appError } from '../common/errors.js';
import type { PaymentIntentRow } from '../db/schema.js';
import { BiddingService } from './bidding.service.js';
import { isProviderName, PaymentGateway, type ProviderName, type SandboxOutcome } from './payment-gateway.js';

const checkoutSchema = z.object({
  bidAmount: z.string().trim(),
  paymentMethod: z.enum(['telebirr', 'cbeBirr', 'chapa', 'bankCard', 'wallet']),
  /** Where the payment page sends the member back to; older apps omit it. */
  client: z.enum(['app', 'web']).optional(),
});

const checkoutBidsSchema = z.object({
  bidAmounts: z.array(z.string().trim()).min(2).max(10),
  paymentMethod: z.enum(['telebirr', 'cbeBirr', 'chapa', 'bankCard', 'wallet']),
  client: z.enum(['app', 'web']).optional(),
});

/** Header each provider signs its webhook with (HMAC-SHA256 of the raw body, hex). */
const SIGNATURE_HEADERS: Record<ProviderName, string[]> = {
  chapa: ['x-chapa-signature', 'chapa-signature'],
  meskelpay: ['x-meskelpay-signature'],
};

/** The intent id we sent as tx_ref, wherever the provider puts it. */
function txRefOf(source: Record<string, unknown> | undefined): string | undefined {
  if (!source) return undefined;
  const data = (source.data ?? {}) as Record<string, unknown>;
  const value = source.tx_ref ?? source.trx_ref ?? data.tx_ref ?? data.trx_ref;
  return typeof value === 'string' && /^[\w.-]{1,100}$/.test(value) ? value : undefined;
}

function escapeHtml(text: string) {
  return text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
}

@Controller()
export class BiddingController {
  constructor(
    private readonly bidding: BiddingService,
    private readonly gateway: PaymentGateway,
  ) {}

  @CustomerOnly()
  @Post('auctions/:id/checkout-bid')
  @HttpCode(200)
  checkout(
    @CurrentUser() me: Principal,
    @Param('id') auctionId: string,
    @Headers('idempotency-key') idempotencyKey: string | undefined,
    @Headers('x-sandbox-outcome') sandboxOutcome: string | undefined,
    @Body({ schema: checkoutSchema }) body: z.infer<typeof checkoutSchema>,
  ) {
    const outcome =
      this.gateway.isSandbox && ['success', 'declined', 'reconciliation'].includes(sandboxOutcome ?? '')
        ? (sandboxOutcome as SandboxOutcome)
        : undefined;
    return this.bidding.checkout(me.id, {
      auctionId,
      bidAmount: body.bidAmount,
      paymentMethod: snake(body.paymentMethod) as PaymentIntentRow['method'],
      idempotencyKey: idempotencyKey ?? '',
      sandboxOutcome: outcome,
      client: body.client,
    });
  }

  @CustomerOnly()
  @Post('auctions/:id/checkout-bids')
  @HttpCode(200)
  checkoutBids(
    @CurrentUser() me: Principal,
    @Param('id') auctionId: string,
    @Headers('idempotency-key') idempotencyKey: string | undefined,
    @Headers('x-sandbox-outcome') sandboxOutcome: string | undefined,
    @Body({ schema: checkoutBidsSchema }) body: z.infer<typeof checkoutBidsSchema>,
  ) {
    const outcome =
      this.gateway.isSandbox && ['success', 'declined', 'reconciliation'].includes(sandboxOutcome ?? '')
        ? (sandboxOutcome as SandboxOutcome)
        : undefined;
    return this.bidding.checkoutMany(me.id, {
      auctionId,
      bidAmounts: body.bidAmounts,
      paymentMethod: snake(body.paymentMethod) as PaymentIntentRow['method'],
      idempotencyKey: idempotencyKey ?? '',
      sandboxOutcome: outcome,
      client: body.client,
    });
  }

  @CustomerOnly()
  @Get('bids/me')
  myBids(@CurrentUser() me: Principal) {
    return this.bidding.myBids(me.id);
  }

  @CustomerOnly()
  @Get('payments/receipts/me')
  myReceipts(@CurrentUser() me: Principal) {
    return this.bidding.myReceipts(me.id);
  }

  /**
   * Live payments: the app polls this while the member pays on the provider's
   * page. Returns the issued tickets once paid, or `status: awaiting_payment`.
   */
  @CustomerOnly()
  @Get('payments/intents/:id')
  @SkipThrottle()
  paymentStatus(@CurrentUser() me: Principal, @Param('id') intentId: string) {
    return this.bidding.paymentStatus(me.id, intentId);
  }

  /**
   * Provider notifications: Chapa / MeskelPay POST webhooks and Chapa's GET
   * callback (`?trx_ref=...`). The notification is only a hint: the payment is
   * confirmed by asking the provider's verify endpoint. When
   * `<PROVIDER>_WEBHOOK_SECRET` is set, POSTs must also carry a valid signature.
   */
  @Public()
  @SkipThrottle()
  @Post('payments/webhooks/:provider')
  @HttpCode(200)
  async webhook(
    @Req() req: RawBodyRequest<Request>,
    @Param('provider') provider: string,
    @Body() body: Record<string, unknown> | undefined,
  ) {
    if (!isProviderName(provider)) throw appError(HttpStatus.NOT_FOUND, 'UNKNOWN_PROVIDER', 'Unknown payment provider.');
    const secret = process.env[`${provider.toUpperCase()}_WEBHOOK_SECRET`];
    if (secret) {
      const raw = req.rawBody ?? Buffer.from(JSON.stringify(body ?? {}));
      const expected = Buffer.from(createHmac('sha256', secret).update(raw).digest('hex'));
      const valid = SIGNATURE_HEADERS[provider].some((name) => {
        const given = Buffer.from(String(req.headers[name] ?? '').replace(/^sha256=/, '').toLowerCase());
        return given.length === expected.length && timingSafeEqual(given, expected);
      });
      if (!valid) throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_SIGNATURE', 'Webhook signature is invalid.');
    }
    const txRef = txRefOf(body) ?? txRefOf(req.query as Record<string, unknown>);
    if (!txRef) return { received: true };
    return { received: true, ...(await this.bidding.confirmFromProvider(txRef)) };
  }

  @Public()
  @SkipThrottle()
  @Get('payments/webhooks/:provider')
  async callback(@Param('provider') provider: string, @Query() query: Record<string, unknown>) {
    if (!isProviderName(provider)) throw appError(HttpStatus.NOT_FOUND, 'UNKNOWN_PROVIDER', 'Unknown payment provider.');
    const txRef = txRefOf(query);
    if (!txRef) return { received: true };
    return { received: true, ...(await this.bidding.confirmFromProvider(txRef)) };
  }

  /** Where the provider sends the member's browser after paying. */
  @Public()
  @Get('payments/return/:id')
  @Header('Content-Type', 'text/html; charset=utf-8')
  @Header('Cache-Control', 'no-store')
  async paymentReturn(@Param('id') intentId: string, @Query('to') to?: string) {
    const { status } = await this.bidding.confirmFromProvider(intentId);
    const web = process.env.APP_WEB_URL ?? 'https://natilotto.pro.et';
    const toApp = to === 'app';
    const back = toApp ? 'Go back to the Nati Lotto app' : 'Go back to the Nati Lotto tab';
    const copy = {
      paid: ['Payment received', `Your tickets are being issued. ${back} to see them.`],
      pending: ['Payment is being confirmed', `This can take a moment. ${back}; it updates on its own.`],
      failed: ['Payment did not go through', `No ticket was issued. ${back} to try again.`],
      unknown: ['Payment not found', `${back} to check your tickets.`],
    }[status];
    // Android: reopen the app (it is already waiting for this payment); if it
    // isn't installed, Chrome falls back to the website.
    const androidPackage = process.env.APP_ANDROID_PACKAGE ?? 'com.natilotto.nati_lotto';
    const href = toApp
      ? `intent://payment/${encodeURIComponent(intentId)}#Intent;scheme=natilotto;package=${androidPackage};` +
        `S.browser_fallback_url=${encodeURIComponent(`${web}/#/my-bids`)};end`
      : `${web}/#/my-bids`;
    const button = toApp ? 'Back to the app' : 'Open Nati Lotto';
    const autoOpen = toApp
      ? `<script>setTimeout(function(){location.href=${JSON.stringify(href).replace(/</g, '\\u003c')}},400)</script>`
      : '';
    return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escapeHtml(copy[0])} · Nati Lotto</title>
<style>body{margin:0;font-family:system-ui,sans-serif;background:#F6F2EA;color:#17150F;display:grid;place-items:center;min-height:100vh}
main{max-width:420px;padding:32px;text-align:center}h1{font-weight:600;font-size:26px;margin:0 0 12px}p{color:#5b564c;line-height:1.5}
a{display:inline-block;margin-top:20px;background:#17150F;color:#F6F2EA;padding:14px 22px;border-radius:999px;text-decoration:none;font-weight:600}</style></head>
<body><main><h1>${escapeHtml(copy[0])}</h1><p>${escapeHtml(copy[1])}</p><a href="${escapeHtml(href)}">${button}</a></main>${autoOpen}</body></html>`;
  }
}
