import { Injectable, Logger } from '@nestjs/common';
import type { PaymentIntentRow } from '../db/schema.js';

export type SandboxOutcome = 'success' | 'declined' | 'reconciliation';

export type ChargeResult =
  | { status: 'verified'; providerReference: string }
  | { status: 'declined'; reason: string }
  /** Money captured, but confirmation arrived too late to issue the ticket now. */
  | { status: 'needs_reconciliation'; providerReference: string };

const PREFIX: Record<PaymentIntentRow['method'], string> = {
  telebirr: 'TELEBIRR',
  cbe_birr: 'CBEBIRR',
  chapa: 'CHAPA',
  bank_card: 'CARD',
};

/**
 * Talks to the payment providers. With `PAYMENTS_MODE=sandbox` the built-in
 * sandbox confirms every charge (or simulates a decline or a reconciliation
 * case when asked). Real Telebirr / CBE Birr / Chapa integrations replace
 * `charge()` with an initiate call and confirm through the signed webhook
 * (`POST /v1/payments/webhooks/:provider`).
 */
@Injectable()
export class PaymentGateway {
  private readonly logger = new Logger(PaymentGateway.name);

  get isSandbox(): boolean {
    return (process.env.PAYMENTS_MODE ?? 'sandbox') === 'sandbox';
  }

  async charge(intent: PaymentIntentRow, outcome: SandboxOutcome = 'success'): Promise<ChargeResult> {
    if (!this.isSandbox) {
      throw new Error(`PAYMENTS_MODE=${process.env.PAYMENTS_MODE} has no provider integration configured`);
    }
    const providerReference = `${PREFIX[intent.method]}-${intent.receiptId.split('-').pop()}`;
    this.logger.log(`[Payment sandbox] ${intent.method} ${intent.amountMinor / 100} ETB for ${intent.id}: ${outcome}`);
    if (outcome === 'declined') return { status: 'declined', reason: 'Sandbox: provider declined the request' };
    if (outcome === 'reconciliation') return { status: 'needs_reconciliation', providerReference };
    return { status: 'verified', providerReference };
  }
}
