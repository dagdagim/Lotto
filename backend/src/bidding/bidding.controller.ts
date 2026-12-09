import { Body, Controller, Get, Headers, HttpCode, HttpStatus, Param, Post, Req, type RawBodyRequest } from '@nestjs/common';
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
import { PaymentGateway, type SandboxOutcome } from './payment-gateway.js';

const checkoutSchema = z.object({
  bidAmount: z.string().trim(),
  paymentMethod: z.enum(['telebirr', 'cbeBirr', 'chapa', 'bankCard']),
});

const checkoutBidsSchema = z.object({
  bidAmounts: z.array(z.string().trim()).min(2).max(10),
  paymentMethod: z.enum(['telebirr', 'cbeBirr', 'chapa', 'bankCard']),
});

const webhookSchema = z.object({
  intentId: z.string().min(1),
  status: z.enum(['succeeded', 'failed']),
  providerReference: z.string().max(120).optional(),
});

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
   * Provider confirmation. The body must be signed:
   * `X-Nati-Signature: sha256=<hex HMAC-SHA256(raw body, PAYMENT_WEBHOOK_SECRET)>`.
   */
  @Public()
  @Post('payments/webhooks/:provider')
  @HttpCode(200)
  webhook(
    @Req() req: RawBodyRequest<Request>,
    @Headers('x-nati-signature') signature: string | undefined,
    @Body({ schema: webhookSchema }) body: z.infer<typeof webhookSchema>,
  ) {
    const secret = process.env.PAYMENT_WEBHOOK_SECRET ?? '';
    const expected = Buffer.from(`sha256=${createHmac('sha256', secret).update(req.rawBody ?? Buffer.alloc(0)).digest('hex')}`);
    const given = Buffer.from(signature ?? '');
    if (!secret || given.length !== expected.length || !timingSafeEqual(given, expected)) {
      throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_SIGNATURE', 'Webhook signature is invalid.');
    }
    return this.bidding.handleProviderConfirmation(body.intentId, body.status === 'succeeded', body.providerReference);
  }
}
