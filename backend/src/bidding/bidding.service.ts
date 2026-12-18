import { HttpStatus, Injectable, Logger } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, asc, desc, eq, gt, inArray, or, sql } from 'drizzle-orm';
import { PAYMENT_METHOD_LABELS, toBidDto, toReceiptDto, type BidJoinRow } from '../common/dto.js';
import { appError, isUniqueViolation } from '../common/errors.js';
import { newId } from '../common/ids.js';
import { canonicalAmount, parseBidAmount, ticketPriceLabel } from '../common/money.js';
import type { Database, Tx } from '../db/database.js';
import {
  auctions,
  bidEntries,
  paymentIntentBids,
  paymentIntents,
  tickets,
  users,
  winners,
  type PaymentIntentRow,
} from '../db/schema.js';
import { NotificationsService, type NewNotification } from '../notifications/notifications.service.js';
import { WalletService } from '../wallet/wallet.service.js';
import { FREE_TICKET_EVERY, freeTicketsInOrder } from './loyalty.js';
import { PaymentGateway, type SandboxOutcome } from './payment-gateway.js';

/** Hosted checkouts that never completed stop holding their numbers after this long. */
const CHECKOUT_HOLD_MS = 30 * 60_000;

export type CheckoutInput = {
  auctionId: string;
  bidAmount: string;
  paymentMethod: PaymentIntentRow['method'];
  idempotencyKey: string;
  sandboxOutcome?: SandboxOutcome;
  /** Where the hosted payment page returns to: the app or the website. */
  client?: 'app' | 'web';
};

type IssueOutcome =
  | { kind: 'issued'; result: CheckoutBatchResult }
  | { kind: 'refunded_closed'; amountMinor: number }
  | { kind: 'refunded_already_picked'; amountMinor: number; amount: string };

/** One member, one lot, one use of each number. */
function alreadyPickedError(amount: string, recoveryHint: string) {
  return appError(
    HttpStatus.CONFLICT,
    'AMOUNT_ALREADY_PICKED',
    `You already picked ${amount} ETB for this prize. Choose a different number.`,
    { recoveryHint },
  );
}

export type CheckoutResult = {
  bid: ReturnType<typeof toBidDto>;
  ticketReference: string;
  receiptId: string;
  paymentReference: string;
  bidAmount: string;
  status: string;
  verifiedAt: Date;
  idempotencyKey: string;
};

/** Live payments: the member must finish paying on the provider's page. */
export type CheckoutPending = {
  status: 'awaiting_payment';
  intentId: string;
  provider: string;
  checkoutUrl: string;
  receiptId: string;
  totalDueEtb: number;
  idempotencyKey: string;
};

export function isPending(result: unknown): result is CheckoutPending {
  return typeof result === 'object' && result !== null && (result as { status?: unknown }).status === 'awaiting_payment';
}

export type CheckoutBatchResult = {
  bids: ReturnType<typeof toBidDto>[];
  receiptId: string;
  paymentReference: string;
  totalPaidEtb: number;
  verifiedAt: Date;
  idempotencyKey: string;
};

@Injectable()
export class BiddingService {
  private readonly logger = new Logger(BiddingService.name);

  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly gateway: PaymentGateway,
    private readonly notifications: NotificationsService,
    private readonly wallet: WalletService,
  ) {}

  // -------------------------------------------------------------------------
  // Checkout: payment -> ticket -> bid
  // -------------------------------------------------------------------------

  async checkout(userId: string, input: CheckoutInput): Promise<CheckoutResult | CheckoutPending> {
    const batch = await this.checkoutMany(userId, { ...input, bidAmounts: [input.bidAmount] });
    if (isPending(batch)) return batch;
    const bid = batch.bids[0];
    return {
      bid,
      ticketReference: bid.ticketReference,
      receiptId: batch.receiptId,
      paymentReference: batch.paymentReference,
      bidAmount: bid.amount,
      status: bid.status,
      verifiedAt: batch.verifiedAt,
      idempotencyKey: batch.idempotencyKey,
    };
  }

  async checkoutMany(
    userId: string,
    input: Omit<CheckoutInput, 'bidAmount'> & { bidAmounts: string[] },
  ): Promise<CheckoutBatchResult | CheckoutPending> {
    if (input.bidAmounts.length < 1 || input.bidAmounts.length > 10) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_TICKET_COUNT', 'Choose between 1 and 10 tickets.');
    }
    const bidAmounts: string[] = [];
    for (const value of input.bidAmounts) {
      const amount = parseBidAmount(value);
      if (!amount) {
        throw appError(HttpStatus.BAD_REQUEST, 'INVALID_BID_AMOUNT', 'Each bid must be from 0.01 to 99.99 ETB with two decimals.');
      }
      bidAmounts.push(canonicalAmount(amount));
    }
    if (new Set(bidAmounts).size !== bidAmounts.length) {
      throw appError(HttpStatus.BAD_REQUEST, 'DUPLICATE_BID_AMOUNTS', 'Each ticket must use a different bid amount.');
    }
    const key = input.idempotencyKey?.trim();
    if (!key || key.length > 200) {
      throw appError(HttpStatus.BAD_REQUEST, 'IDEMPOTENCY_KEY_REQUIRED', 'An Idempotency-Key header is required.');
    }

    let intent = await this.findIntent(userId, key);
    if (intent) {
      const savedAmounts = await this.bidAmountsForIntent(intent);
      if (intent.auctionId !== input.auctionId || !this.sameAmounts(savedAmounts, bidAmounts)) {
        throw appError(HttpStatus.CONFLICT, 'IDEMPOTENCY_KEY_REUSED', 'This idempotency key was used for a different ticket order.');
      }
      if (intent.status === 'refunded') {
        throw appError(HttpStatus.CONFLICT, 'PAYMENT_REFUNDED', 'This payment was refunded; no ticket was issued.', {
          recoveryHint: 'Start a new checkout to bid again.',
        });
      }
      if (intent.status === 'reconciliation_pending') throw this.reconciliationError();
    } else {
      this.assertMethodAvailable(input.paymentMethod);
      const priceMinor = await this.assertAcceptingBids(input.auctionId);
      // Before any money moves. Rechecked under the lot's lock at issuance.
      await this.assertNotPickedYet(userId, input.auctionId, bidAmounts);
      // Every 10th ticket on a lot is free; the price is fixed when the order is made.
      const free = freeTicketsInOrder(await this.ticketsOwned(userId, input.auctionId), bidAmounts.length);
      const dueMinor = priceMinor * (bidAmounts.length - free);
      if (input.paymentMethod === 'wallet' && dueMinor > 0) {
        const balance = await this.wallet.balanceMinor(userId);
        if (balance < dueMinor) throw insufficientBalance(balance, dueMinor);
      }
      intent = await this.createIntent(
        userId,
        key,
        input.auctionId,
        bidAmounts,
        input.paymentMethod,
        priceMinor * (bidAmounts.length - free),
      );
      const savedAmounts = await this.bidAmountsForIntent(intent);
      if (intent.auctionId !== input.auctionId || !this.sameAmounts(savedAmounts, bidAmounts)) {
        throw appError(HttpStatus.CONFLICT, 'IDEMPOTENCY_KEY_REUSED', 'This idempotency key was used for a different ticket order.');
      }
    }

    // An order made only of free tickets needs no payment provider.
    if (intent.amountMinor === 0 && intent.status === 'awaiting_provider') {
      const [settled] = await this.db
        .update(paymentIntents)
        .set({
          status: 'verified',
          providerReference: `FREE-${intent.receiptId.split('-').pop()}`,
          verifiedAt: new Date(),
          failureReason: null,
        })
        .where(and(eq(paymentIntents.id, intent.id), eq(paymentIntents.status, 'awaiting_provider')))
        .returning();
      return this.issueOrFail((settled ?? intent).id);
    }

    if (intent.method === 'wallet' && (intent.status === 'awaiting_provider' || intent.status === 'failed')) {
      await this.payFromWallet(intent);
      return this.issueOrFail(intent.id);
    }

    if (!this.gateway.isSandbox && (intent.status === 'awaiting_provider' || intent.status === 'failed')) {
      return this.continueHostedCheckout(intent, input.client);
    }

    if (intent.status === 'awaiting_provider' || intent.status === 'failed') {
      const charge = await this.gateway.charge(intent, input.sandboxOutcome);
      if (charge.status === 'declined') {
        await this.db
          .update(paymentIntents)
          .set({ status: 'failed', failureReason: charge.reason })
          .where(eq(paymentIntents.id, intent.id));
        throw appError(
          HttpStatus.PAYMENT_REQUIRED,
          'PROVIDER_DECLINED',
          `${PAYMENT_METHOD_LABELS[intent.method]} did not confirm the ${ticketPriceLabel(intent.amountMinor)} payment request.`,
          { recoveryHint: 'No ticket was issued and no charge occurred. Check your balance or try another method.' },
        );
      }
      const status = charge.status === 'verified' ? 'verified' : 'reconciliation_pending';
      [intent] = await this.db
        .update(paymentIntents)
        .set({ status, providerReference: charge.providerReference, verifiedAt: new Date(), failureReason: null })
        .where(eq(paymentIntents.id, intent.id))
        .returning();
      if (status === 'reconciliation_pending') throw this.reconciliationError();
    }

    return this.issueOrFail(intent.id);
  }

  // -------------------------------------------------------------------------
  // Nati Wallet
  // -------------------------------------------------------------------------

  /**
   * Takes the order's price from the member's wallet and marks it paid, in
   * one transaction. A concurrent request for the same order finds it already
   * paid and charges nothing.
   */
  private async payFromWallet(intent: PaymentIntentRow): Promise<void> {
    try {
      await this.db.transaction(async (tx) => {
        const [locked] = await tx.select().from(paymentIntents).where(eq(paymentIntents.id, intent.id)).for('update');
        if (locked.status !== 'awaiting_provider' && locked.status !== 'failed') return;
        const [lot] = await tx.select({ lotCode: auctions.lotCode }).from(auctions).where(eq(auctions.id, locked.auctionId));
        await this.wallet.debitForOrder(tx, locked, `Tickets for ${lot?.lotCode ?? 'a prize'} · ${locked.receiptId}`);
        await tx
          .update(paymentIntents)
          .set({
            status: 'verified',
            providerReference: `WALLET-${locked.receiptId.split('-').pop()}`,
            verifiedAt: new Date(),
            failureReason: null,
          })
          .where(eq(paymentIntents.id, locked.id));
      });
    } catch (error) {
      if ((error as { response?: { code?: string } }).response?.code === 'INSUFFICIENT_WALLET_BALANCE') {
        // Failed orders hold no numbers, so the member can top up and retry.
        await this.db
          .update(paymentIntents)
          .set({ status: 'failed', failureReason: 'Wallet balance too low' })
          .where(and(eq(paymentIntents.id, intent.id), eq(paymentIntents.status, 'awaiting_provider')));
      }
      throw error;
    }
  }

  /**
   * Chapa and cards stay closed while the Chapa account runs on test keys:
   * a test payment would hand out real tickets for no money.
   */
  private assertMethodAvailable(method: PaymentIntentRow['method']) {
    if (method === 'wallet' || this.gateway.isSandbox) return;
    if (this.gateway.isTestMode(method)) {
      throw appError(HttpStatus.CONFLICT, 'PAYMENT_METHOD_UNAVAILABLE', `${PAYMENT_METHOD_LABELS[method]} is coming soon.`, {
        recoveryHint: 'Pay with your Nati Wallet: add money by Telebirr or CBE transfer.',
      });
    }
  }

  // -------------------------------------------------------------------------
  // Live payments: hosted checkout on Chapa / MeskelPay
  // -------------------------------------------------------------------------

  /** Opens the provider page for a new intent, or picks an unfinished one back up. */
  private async continueHostedCheckout(
    intent: PaymentIntentRow,
    client?: 'app' | 'web',
  ): Promise<CheckoutBatchResult | CheckoutPending> {
    if (intent.status === 'failed') {
      throw appError(HttpStatus.PAYMENT_REQUIRED, 'PAYMENT_FAILED', 'This payment did not go through.', {
        recoveryHint: 'No ticket was issued. Start a new checkout to try again.',
      });
    }
    if (intent.checkoutUrl) {
      // The member may already have paid (e.g. the app was closed mid-payment).
      const settled = await this.settleFromProvider(intent);
      return settled ?? this.pendingFor(intent);
    }
    const [payer] = await this.db
      .select({ fullName: users.fullName, email: users.email, phoneE164: users.phoneE164 })
      .from(users)
      .where(eq(users.id, intent.userId));
    const [lot] = await this.db.select({ lotCode: auctions.lotCode }).from(auctions).where(eq(auctions.id, intent.auctionId));
    const [firstName, ...rest] = (payer?.fullName ?? '').trim().split(/\s+/).filter(Boolean);
    const provider = this.gateway.providerFor(intent.method);
    const base = (process.env.API_PUBLIC_URL ?? 'https://nati-lotto-api.vercel.app').replace(/\/+$/, '');
    let checkout;
    try {
      checkout = await this.gateway.startCheckout(
        intent,
        {
          firstName: firstName ?? 'Nati',
          lastName: rest.join(' ') || 'Member',
          email: payer?.email ?? null,
          phoneE164: payer?.phoneE164 ?? null,
        },
        {
          lotCode: lot?.lotCode ?? 'Nati Lotto',
          callbackUrl: `${base}/v1/payments/webhooks/${provider}`,
          returnUrl: `${base}/v1/payments/return/${intent.id}${client === 'app' ? '?to=app' : ''}`,
        },
      );
    } catch (error) {
      this.logger.error(`Could not open ${provider} checkout for ${intent.id}: ${(error as Error).message}`);
      await this.db
        .update(paymentIntents)
        .set({ status: 'failed', failureReason: `Checkout could not be opened: ${(error as Error).message}`.slice(0, 300) })
        .where(eq(paymentIntents.id, intent.id));
      throw appError(HttpStatus.SERVICE_UNAVAILABLE, 'PAYMENT_PROVIDER_UNAVAILABLE', "We couldn't open the payment page right now.", {
        recoveryHint: 'You were not charged. Try again in a moment or pick another payment method.',
      });
    }
    const [updated] = await this.db
      .update(paymentIntents)
      .set({ provider: checkout.provider, checkoutUrl: checkout.checkoutUrl })
      .where(eq(paymentIntents.id, intent.id))
      .returning();
    return this.pendingFor(updated);
  }

  private pendingFor(intent: PaymentIntentRow): CheckoutPending {
    return {
      status: 'awaiting_payment',
      intentId: intent.id,
      provider: intent.provider ?? '',
      checkoutUrl: intent.checkoutUrl ?? '',
      receiptId: intent.receiptId,
      totalDueEtb: intent.amountMinor / 100,
      idempotencyKey: intent.idempotencyKey,
    };
  }

  /**
   * Checks an unfinished hosted payment with its provider. Paid: marks it
   * verified and issues the tickets (returns the result). Failed: marks it
   * failed and throws. Still open: returns null.
   */
  private async settleFromProvider(intent: PaymentIntentRow): Promise<CheckoutBatchResult | null> {
    const outcome = await this.gateway.verify(intent);
    if (outcome.status === 'pending') return null;
    if (outcome.status === 'failed') {
      await this.db
        .update(paymentIntents)
        .set({ status: 'failed', failureReason: outcome.reason.slice(0, 300) })
        .where(and(eq(paymentIntents.id, intent.id), eq(paymentIntents.status, 'awaiting_provider')));
      throw appError(HttpStatus.PAYMENT_REQUIRED, 'PAYMENT_FAILED', 'This payment did not go through.', {
        recoveryHint: 'No ticket was issued. Start a new checkout to try again.',
      });
    }
    await this.db
      .update(paymentIntents)
      .set({ status: 'verified', providerReference: outcome.providerReference, verifiedAt: new Date(), failureReason: null })
      .where(and(eq(paymentIntents.id, intent.id), inArray(paymentIntents.status, ['awaiting_provider', 'failed'])));
    return this.issueOrFail(intent.id);
  }

  /**
   * The app polls this while the member pays on the provider's page:
   * 200 with the tickets once paid, 202-style pending body until then.
   */
  async paymentStatus(userId: string, intentId: string): Promise<CheckoutBatchResult | CheckoutPending> {
    const [intent] = await this.db
      .select()
      .from(paymentIntents)
      .where(and(eq(paymentIntents.id, intentId), eq(paymentIntents.userId, userId)))
      .limit(1);
    if (!intent) throw appError(HttpStatus.NOT_FOUND, 'PAYMENT_NOT_FOUND', 'Payment not found.');
    switch (intent.status) {
      case 'awaiting_provider': {
        if (!intent.checkoutUrl) return this.pendingFor(intent);
        return (await this.settleFromProvider(intent)) ?? this.pendingFor(intent);
      }
      case 'verified':
        return this.issueOrFail(intent.id);
      case 'reconciliation_pending':
        throw this.reconciliationError();
      case 'refunded':
        throw appError(HttpStatus.CONFLICT, 'PAYMENT_REFUNDED', 'This payment was refunded; no ticket was issued.', {
          recoveryHint: intent.failureReason ?? 'Start a new checkout to bid again.',
        });
      default:
        throw appError(HttpStatus.PAYMENT_REQUIRED, 'PAYMENT_FAILED', 'This payment did not go through.', {
          recoveryHint: 'No ticket was issued. Start a new checkout to try again.',
        });
    }
  }

  /**
   * Provider webhook / callback / return page: never trusts the notification
   * itself, only what the provider's verify endpoint says about the intent.
   */
  async confirmFromProvider(intentId: string): Promise<{ status: 'paid' | 'pending' | 'failed' | 'unknown' }> {
    const [intent] = await this.db.select().from(paymentIntents).where(eq(paymentIntents.id, intentId)).limit(1);
    if (!intent || !intent.provider) return { status: 'unknown' };
    if (intent.status === 'verified' || intent.status === 'reconciliation_pending') {
      await this.issueOrFail(intent.id).catch((e: Error) => this.logger.warn(`Issuance for ${intent.id}: ${e.message}`));
      return { status: 'paid' };
    }
    if (intent.status !== 'awaiting_provider') return { status: intent.status === 'refunded' ? 'paid' : 'failed' };
    try {
      const result = await this.settleFromProvider(intent);
      return { status: result ? 'paid' : 'pending' };
    } catch (error) {
      const code = (error as { response?: { code?: string } }).response?.code;
      if (code === 'PAYMENT_FAILED') return { status: 'failed' };
      // Paid, but the ticket couldn't be issued (lot closed / number taken): money is recorded.
      this.logger.warn(`Provider confirmation for ${intent.id}: ${(error as Error).message}`);
      return { status: 'paid' };
    }
  }

  private sameAmounts(left: string[], right: string[]) {
    return left.length === right.length && left.every((amount, index) => amount === right[index]);
  }

  private async bidAmountsForIntent(intent: PaymentIntentRow, db: Database | Tx = this.db): Promise<string[]> {
    const rows = await db
      .select({ amount: paymentIntentBids.bidAmount })
      .from(paymentIntentBids)
      .where(eq(paymentIntentBids.paymentIntentId, intent.id))
      .orderBy(asc(paymentIntentBids.position));
    return rows.length > 0 ? rows.map((row) => canonicalAmount(row.amount)) : [canonicalAmount(intent.bidAmount)];
  }

  /** Issues every ticket for a captured payment in one transaction. */
  async issueOrFail(intentId: string): Promise<CheckoutBatchResult> {
    let outcome: IssueOutcome;
    try {
      outcome = await this.issueTicketAndBid(intentId);
    } catch (error) {
      this.logger.error(`Ticket issuance failed for ${intentId}`, error as Error);
      await this.db
        .update(paymentIntents)
        .set({ status: 'reconciliation_pending' })
        .where(and(eq(paymentIntents.id, intentId), eq(paymentIntents.status, 'verified')));
      throw this.reconciliationError();
    }
    if (outcome.kind === 'refunded_already_picked') {
      throw alreadyPickedError(
        outcome.amount,
        `Your ${ticketPriceLabel(outcome.amountMinor)} payment for this ticket has been refunded.`,
      );
    }
    if (outcome.kind === 'refunded_closed') {
      throw appError(HttpStatus.CONFLICT, 'AUCTION_CLOSED', 'This auction closed before your ticket could be issued.', {
        recoveryHint: `Your ${ticketPriceLabel(outcome.amountMinor)} payment has been refunded. Browse other live auctions on Nati Lotto.`,
      });
    }
    return outcome.result;
  }

  private reconciliationError() {
    return appError(
      HttpStatus.CONFLICT,
      'RECONCILIATION_PENDING',
      'Payment confirmation reached the reconciliation queue while securing your ticket.',
      {
        recoveryHint: 'Tap Retry Verification using the same transaction — you will NOT be charged twice.',
        needsReconciliation: true,
      },
    );
  }

  /** Returns the lot's ticket price, which this checkout will charge. */
  private async assertAcceptingBids(auctionId: string): Promise<number> {
    const [auction] = await this.db
      .select({ status: auctions.status, closesAt: auctions.closesAt, ticketPriceMinor: auctions.ticketPriceMinor })
      .from(auctions)
      .where(eq(auctions.id, auctionId))
      .limit(1);
    if (!auction) throw appError(HttpStatus.NOT_FOUND, 'AUCTION_NOT_FOUND', 'Auction not found.');
    if (auction.status !== 'live' || auction.closesAt <= new Date()) {
      throw appError(HttpStatus.CONFLICT, 'AUCTION_CLOSED', 'This auction has closed and can no longer accept bids.', {
        recoveryHint: 'Browse other live auctions on Nati Lotto.',
      });
    }
    return auction.ticketPriceMinor;
  }

  /**
   * Rejects a number this member already holds on this lot, or one they are
   * paying for right now under another checkout.
   */
  private async assertNotPickedYet(userId: string, auctionId: string, amounts: string[]) {
    const [bid] = await this.db
      .select({ amount: bidEntries.amount })
      .from(bidEntries)
      .where(and(eq(bidEntries.userId, userId), eq(bidEntries.auctionId, auctionId), inArray(bidEntries.amount, amounts)))
      .limit(1);
    if (bid) throw alreadyPickedError(canonicalAmount(bid.amount), 'You were not charged.');

    const holdSince = new Date(Date.now() - CHECKOUT_HOLD_MS);
    const pendingIntents = await this.db
      .select({ id: paymentIntents.id, bidAmount: paymentIntents.bidAmount })
      .from(paymentIntents)
      .where(
        and(
          eq(paymentIntents.userId, userId),
          eq(paymentIntents.auctionId, auctionId),
          or(
            inArray(paymentIntents.status, ['verified', 'reconciliation_pending']),
            // An unfinished hosted checkout holds its numbers for a while, then lets the member retry.
            and(eq(paymentIntents.status, 'awaiting_provider'), gt(paymentIntents.createdAt, holdSince)),
          ),
        ),
      );
    if (pendingIntents.length === 0) return;

    const pendingAmounts = await this.db
      .select({ paymentIntentId: paymentIntentBids.paymentIntentId, amount: paymentIntentBids.bidAmount })
      .from(paymentIntentBids)
      .where(inArray(paymentIntentBids.paymentIntentId, pendingIntents.map((intent) => intent.id)));
    const requested = new Set(amounts);
    const conflict = pendingAmounts.find((pending) => requested.has(canonicalAmount(pending.amount)));
    if (conflict) throw alreadyPickedError(canonicalAmount(conflict.amount), 'You were not charged.');

    const linkedIntents = new Set(pendingAmounts.map((pending) => pending.paymentIntentId));
    const legacyConflict = pendingIntents.find(
      (intent) => !linkedIntents.has(intent.id) && requested.has(canonicalAmount(intent.bidAmount)),
    );
    if (legacyConflict) throw alreadyPickedError(canonicalAmount(legacyConflict.bidAmount), 'You were not charged.');
  }

  private findIntent(userId: string, key: string) {
    return this.db
      .select()
      .from(paymentIntents)
      .where(and(eq(paymentIntents.userId, userId), eq(paymentIntents.idempotencyKey, key)))
      .limit(1)
      .then((r) => r[0]);
  }

  private async createIntent(
    userId: string,
    key: string,
    auctionId: string,
    amounts: string[],
    method: PaymentIntentRow['method'],
    priceMinor: number,
  ): Promise<PaymentIntentRow> {
    const [{ n }] = await this.db.execute<{ n: string }>(sql`select nextval('receipt_ref_seq') as n`).then((r) => r.rows);
    try {
      return await this.db.transaction(async (tx) => {
        const [row] = await tx
          .insert(paymentIntents)
          .values({
            id: newId('pay'),
            userId,
            auctionId,
            idempotencyKey: key,
            method,
            amountMinor: priceMinor,
            bidAmount: amounts[0],
            receiptId: `RCP-${new Date().getFullYear()}-${n}`,
          })
          .returning();
        await tx.insert(paymentIntentBids).values(
          amounts.map((bidAmount, position) => ({
            paymentIntentId: row.id,
            position,
            bidAmount,
          })),
        );
        return row;
      });
    } catch (error) {
      // A concurrent request with the same key won the insert: continue with its intent.
      if (isUniqueViolation(error)) {
        const existing = await this.findIntent(userId, key);
        if (existing) return existing;
      }
      throw error;
    }
  }

  /**
   * One transaction, with the auction row locked so bids on the same lot are
   * counted one at a time: issue every ticket, record each bid, and turn any
   * CURRENTLY_UNIQUE bids with matching amounts into DUPLICATE.
   */
  private issueTicketAndBid(intentId: string): Promise<IssueOutcome> {
    return this.db.transaction(async (tx) => {
      const [intent] = await tx.select().from(paymentIntents).where(eq(paymentIntents.id, intentId)).for('update');
      const [auction] = await tx.select().from(auctions).where(eq(auctions.id, intent.auctionId)).for('update');

      const existing = await tx.select({ id: tickets.id }).from(tickets).where(eq(tickets.paymentIntentId, intent.id));
      if (existing.length > 0) {
        return { kind: 'issued', result: await this.resultFor(tx, intent) } as const;
      }

      const bidAmounts = await this.bidAmountsForIntent(intent, tx);
      const now = new Date();
      if (auction.status !== 'live' || auction.closesAt <= now) {
        await tx
          .update(paymentIntents)
          .set({ status: 'refunded', refundedAt: now, failureReason: 'Auction closed before ticket issuance' })
          .where(eq(paymentIntents.id, intent.id));
        await this.wallet.refundOrder(tx, intent, `Refund: ${auction.lotCode} closed · ${intent.receiptId}`);
        await this.notifications.notify(
          [
            {
              userId: intent.userId,
              type: 'payment_success',
              title: `${ticketPriceLabel(intent.amountMinor)} Refunded`,
              body: `${auction.title} closed before your tickets could be issued. Receipt ${intent.receiptId} has been refunded.`,
              auctionId: auction.id,
            },
          ],
          tx,
        );
        return { kind: 'refunded_closed', amountMinor: intent.amountMinor } as const;
      }

      const sameAmount = await tx
        .select({
          id: bidEntries.id,
          amount: bidEntries.amount,
          userId: bidEntries.userId,
          status: bidEntries.status,
          ticketReference: tickets.reference,
          notifyBidStatus: users.notifyBidStatus,
        })
        .from(bidEntries)
        .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
        .innerJoin(users, eq(users.id, bidEntries.userId))
        .where(and(eq(bidEntries.auctionId, auction.id), inArray(bidEntries.amount, bidAmounts)));
      const mine = sameAmount.find((bid) => bid.userId === intent.userId);
      if (mine) {
        const amount = canonicalAmount(mine.amount);
        await tx
          .update(paymentIntents)
          .set({ status: 'refunded', refundedAt: now, failureReason: `Number ${amount} already picked on this lot` })
          .where(eq(paymentIntents.id, intent.id));
        await this.wallet.refundOrder(tx, intent, `Refund: ${amount} already picked · ${intent.receiptId}`);
        await this.notifications.notify(
          [
            {
              userId: intent.userId,
              type: 'payment_success',
              title: `${ticketPriceLabel(intent.amountMinor)} Refunded`,
              body: `You already picked ${amount} ETB for ${auction.title}. The full ${ticketPriceLabel(intent.amountMinor)} order was refunded.`,
              auctionId: auction.id,
            },
          ],
          tx,
        );
        return { kind: 'refunded_already_picked', amountMinor: intent.amountMinor, amount } as const;
      }

      const flipped = sameAmount.filter((b) => b.status === 'currently_unique');
      if (flipped.length > 0) {
        await tx
          .update(bidEntries)
          .set({ status: 'duplicate', wasPreviouslyUnique: true, statusUpdatedAt: now })
          .where(inArray(bidEntries.id, flipped.map((b) => b.id)));
      }

      const ownedBefore = await this.ticketsOwned(intent.userId, auction.id, tx);
      const prior = ownedBefore > 0;
      const freeInOrder = freeTicketsInOrder(ownedBefore, bidAmounts.length);

      const newBids: { amount: string; status: 'currently_unique' | 'duplicate'; ticketReference: string }[] = [];
      for (const amount of bidAmounts) {
        const [{ n }] = await tx.execute<{ n: string }>(sql`select nextval('ticket_ref_seq') as n`).then((r) => r.rows);
        const ticketReference = `NL-TKT-${n}`;
        const ticketId = newId('tkt');
        const status = sameAmount.some((bid) => canonicalAmount(bid.amount) === amount) ? 'duplicate' : 'currently_unique';
        await tx.insert(tickets).values({
          id: ticketId,
          reference: ticketReference,
          userId: intent.userId,
          auctionId: auction.id,
          paymentIntentId: intent.id,
        });
        await tx.insert(bidEntries).values({
          id: newId('bid'),
          ticketId,
          userId: intent.userId,
          auctionId: auction.id,
          amount,
          status,
          createdAt: now,
        });
        newBids.push({ amount, status, ticketReference });
      }

      await tx
        .update(auctions)
        .set({
          ticketsIssued: sql`${auctions.ticketsIssued} + ${bidAmounts.length}`,
          participantsCount: sql`${auctions.participantsCount} + ${prior ? 0 : 1}`,
        })
        .where(eq(auctions.id, auction.id));

      if (intent.status !== 'verified') {
        await tx.update(paymentIntents).set({ status: 'verified' }).where(eq(paymentIntents.id, intent.id));
      }

      const notes: NewNotification[] = [
        intent.amountMinor === 0
          ? {
              userId: intent.userId,
              type: 'payment_success',
              title: 'Free Ticket Issued',
              body: `Your ${ordinal(ownedBefore + bidAmounts.length)} ticket on ${auction.title} is free. Every ${FREE_TICKET_EVERY}th ticket is on us.`,
              auctionId: auction.id,
            }
          : {
              userId: intent.userId,
              type: 'payment_success',
              title: `${ticketPriceLabel(intent.amountMinor)} Payment Verified`,
              body:
                `Receipt ${intent.receiptId} via ${PAYMENT_METHOD_LABELS[intent.method]} confirmed. ${bidAmounts.length} tickets issued for ${auction.title}.` +
                (freeInOrder > 0 ? ` ${freeInOrder === 1 ? 'One ticket was' : `${freeInOrder} tickets were`} free.` : ''),
              auctionId: auction.id,
            },
        ...newBids.map((bid) => ({
          userId: intent.userId,
          type: 'bid_accepted' as const,
          title: `Bid Accepted: ${bid.amount} ETB`,
          body: `Ticket ${bid.ticketReference} is ${bid.status === 'currently_unique' ? 'CURRENTLY UNIQUE' : 'DUPLICATE'}. Status may change until the auction closes.`,
          auctionId: auction.id,
          ticketReference: bid.ticketReference,
        })),
        // Players whose unique number was just matched (Bid Status Alerts on).
        ...flipped
          .filter((bid) => bid.notifyBidStatus)
          .map((bid) => ({
            userId: bid.userId,
            type: 'bid_status_changed' as const,
            title: `${canonicalAmount(bid.amount)} ETB is no longer unique`,
            body: `Another player also picked ${canonicalAmount(bid.amount)} ETB on ${auction.title}, so ticket ${bid.ticketReference} can't win now. Pick another number before the prize closes.`,
            auctionId: auction.id,
            ticketReference: bid.ticketReference,
          })),
      ];
      await this.notifications.notify(notes, tx);

      const [fresh] = await tx.select().from(paymentIntents).where(eq(paymentIntents.id, intent.id));
      return { kind: 'issued', result: await this.resultFor(tx, fresh) } as const;
    });
  }

  private async resultFor(tx: Database | Tx, intent: PaymentIntentRow): Promise<CheckoutBatchResult> {
    const rows = await this.bidQuery(tx)
      .where(eq(tickets.paymentIntentId, intent.id))
      .orderBy(asc(tickets.reference));
    const bids = rows.map(toBidDto);
    return {
      bids,
      receiptId: intent.receiptId,
      paymentReference: intent.providerReference ?? '',
      totalPaidEtb: intent.amountMinor / 100,
      verifiedAt: intent.verifiedAt ?? rows[0].bid.createdAt,
      idempotencyKey: intent.idempotencyKey,
    };
  }

  // -------------------------------------------------------------------------
  // Reads
  // -------------------------------------------------------------------------

  bidQuery(db: Database | Tx = this.db) {
    return db
      .select({
        bid: bidEntries,
        ticketReference: tickets.reference,
        receiptId: paymentIntents.receiptId,
        method: paymentIntents.method,
        paidMinor: auctions.ticketPriceMinor,
        auction: {
          id: auctions.id,
          title: auctions.title,
          images: auctions.images,
          closesAt: auctions.closesAt,
          status: auctions.status,
        },
        /** The lot's winning lowest unique bid, once it has been settled with a winner. */
        winningAmount: winners.winningAmount,
        // Position among the member's tickets on this lot, in issue order.
        ticketPosition: sql<number>`(
          select count(*)::int from tickets t2
          where t2.user_id = ${tickets.userId} and t2.auction_id = ${tickets.auctionId}
            and cast(substring(t2.reference from 8) as bigint) <= cast(substring(${tickets.reference} from 8) as bigint)
        )`,
      })
      .from(bidEntries)
      .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
      .innerJoin(paymentIntents, eq(paymentIntents.id, tickets.paymentIntentId))
      .innerJoin(auctions, eq(auctions.id, bidEntries.auctionId))
      .leftJoin(winners, eq(winners.auctionId, bidEntries.auctionId))
      .$dynamic();
  }

  /** Tickets the member already holds on a lot (issued, not merely ordered). */
  private async ticketsOwned(userId: string, auctionId: string, db: Database | Tx = this.db): Promise<number> {
    const [row] = await db
      .select({ n: sql<number>`count(*)::int` })
      .from(tickets)
      .where(and(eq(tickets.userId, userId), eq(tickets.auctionId, auctionId)));
    return row?.n ?? 0;
  }

  async myBids(userId: string) {
    const rows: BidJoinRow[] = await this.bidQuery()
      .where(eq(bidEntries.userId, userId))
      .orderBy(desc(bidEntries.createdAt))
      .limit(200);
    return rows.map(toBidDto);
  }

  async myReceipts(userId: string) {
    const rows = await this.db
      .select({
        p: paymentIntents,
        auctionTitle: auctions.title,
        ticketReferences: sql<string[]>`coalesce(
          (select array_agg(t.reference order by t.reference) from tickets t where t.payment_intent_id = ${paymentIntents.id}),
          array[]::text[]
        )`,
      })
      .from(paymentIntents)
      .innerJoin(auctions, eq(auctions.id, paymentIntents.auctionId))
      .where(
        and(
          eq(paymentIntents.userId, userId),
          inArray(paymentIntents.status, ['verified', 'reconciliation_pending', 'refunded']),
        ),
      )
      .orderBy(desc(paymentIntents.createdAt))
      .limit(200);
    return rows.map((r) => toReceiptDto(r.p, r.auctionTitle, r.ticketReferences));
  }

  // -------------------------------------------------------------------------
  // Provider webhooks and admin recovery
  // -------------------------------------------------------------------------

  async handleProviderConfirmation(intentId: string, succeeded: boolean, providerReference?: string) {
    const [intent] = await this.db.select().from(paymentIntents).where(eq(paymentIntents.id, intentId)).limit(1);
    if (!intent) throw appError(HttpStatus.NOT_FOUND, 'PAYMENT_NOT_FOUND', 'Payment intent not found.');
    if (!succeeded) {
      if (intent.status === 'awaiting_provider') {
        await this.db.update(paymentIntents).set({ status: 'failed', failureReason: 'Provider reported failure' }).where(eq(paymentIntents.id, intentId));
      }
      return { received: true };
    }
    if (intent.status === 'awaiting_provider' || intent.status === 'failed') {
      await this.db
        .update(paymentIntents)
        .set({ status: 'verified', providerReference: providerReference ?? intent.providerReference, verifiedAt: new Date() })
        .where(eq(paymentIntents.id, intentId));
    }
    if (intent.status !== 'refunded') {
      await this.issueOrFail(intentId).catch((e) => this.logger.warn(`Webhook issuance for ${intentId}: ${e.message}`));
    }
    return { received: true };
  }

  /** Admin: retry issuance for a captured payment stuck in reconciliation. */
  retryIssuance(intentId: string) {
    return this.issueOrFail(intentId);
  }

  /** Admin: refund a payment that has no ticket. */
  async refund(intentId: string, reason: string) {
    return this.db.transaction(async (tx) => {
      const [intent] = await tx.select().from(paymentIntents).where(eq(paymentIntents.id, intentId)).for('update');
      if (!intent) throw appError(HttpStatus.NOT_FOUND, 'PAYMENT_NOT_FOUND', 'Payment intent not found.');
      const [ticket] = await tx.select({ id: tickets.id }).from(tickets).where(eq(tickets.paymentIntentId, intentId));
      if (ticket) {
        throw appError(HttpStatus.CONFLICT, 'TICKET_ALREADY_ISSUED', 'A ticket was issued for this payment; cancel the auction to refund it.');
      }
      if (intent.status === 'refunded') return intent;
      const [updated] = await tx
        .update(paymentIntents)
        .set({ status: 'refunded', refundedAt: new Date(), failureReason: reason })
        .where(eq(paymentIntents.id, intentId))
        .returning();
      await this.wallet.refundOrder(tx, intent, `Refund · ${intent.receiptId}`);
      await this.notifications.notify(
        [
          {
            userId: intent.userId,
            type: 'payment_success',
            title: `${ticketPriceLabel(intent.amountMinor)} Refunded`,
            body: `Receipt ${intent.receiptId} was refunded. ${reason}`,
            auctionId: intent.auctionId,
          },
        ],
        tx,
      );
      return updated;
    });
  }
}

function insufficientBalance(haveMinor: number, needMinor: number) {
  return appError(HttpStatus.PAYMENT_REQUIRED, 'INSUFFICIENT_WALLET_BALANCE', 'Your wallet balance is too low for this order.', {
    recoveryHint: `You have ${haveMinor / 100} ETB and need ${needMinor / 100} ETB. Add money to your wallet, then try again.`,
    balanceEtb: haveMinor / 100,
    requiredEtb: needMinor / 100,
  });
}

/** 1st, 2nd, 3rd, 4th, ... 11th, 12th, 13th, 21st ... */
function ordinal(n: number): string {
  const tens = n % 100;
  if (tens >= 11 && tens <= 13) return `${n}th`;
  return `${n}${({ 1: 'st', 2: 'nd', 3: 'rd' } as Record<number, string>)[n % 10] ?? 'th'}`;
}
