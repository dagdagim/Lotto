import { HttpStatus, Injectable } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, count, desc, eq, ilike, or, sql, type SQL } from 'drizzle-orm';
import { appError, isUniqueViolation } from '../common/errors.js';
import { newId } from '../common/ids.js';
import { pageOffset, type Page } from '../common/pagination.js';
import type { Database, Tx } from '../db/database.js';
import {
  users,
  walletDeposits,
  walletLedger,
  type PaymentIntentRow,
  type WalletDepositRow,
  type WalletLedgerRow,
} from '../db/schema.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { DepositAlerts } from './deposit-alerts.js';
import { depositAccounts, type DepositChannel } from './wallet-accounts.js';

/** Smallest and largest top-up a member can claim, in ETB. */
export const MIN_DEPOSIT_ETB = 10;
export const MAX_DEPOSIT_ETB = 100_000;
/** Claims waiting for review per member; stops a flood of fake claims. */
const MAX_PENDING_DEPOSITS = 5;

export type Screenshot = { data: Buffer; mime: string };

export type NewDeposit = {
  channel: DepositChannel;
  amountEtb: number;
  transactionId?: string;
  screenshot?: Screenshot;
};

const etb = (minor: number) => minor / 100;

export function toDepositDto(d: Omit<WalletDepositRow, 'screenshot'> & { hasScreenshot: boolean }) {
  return {
    id: d.id,
    channel: d.channel,
    amountEtb: etb(d.amountMinor),
    approvedAmountEtb: d.approvedAmountMinor === null ? null : etb(d.approvedAmountMinor),
    transactionId: d.transactionId,
    hasScreenshot: d.hasScreenshot,
    status: d.status,
    rejectionReason: d.rejectionReason,
    createdAt: d.createdAt,
    reviewedAt: d.reviewedAt,
  };
}

export function toLedgerDto(e: WalletLedgerRow) {
  return {
    id: e.id,
    kind: e.kind,
    amountEtb: etb(e.deltaMinor),
    balanceAfterEtb: etb(e.balanceAfterMinor),
    note: e.note,
    createdAt: e.createdAt,
  };
}

/** Every deposit column except the image bytes. */
const depositColumns = {
  id: walletDeposits.id,
  userId: walletDeposits.userId,
  channel: walletDeposits.channel,
  amountMinor: walletDeposits.amountMinor,
  approvedAmountMinor: walletDeposits.approvedAmountMinor,
  transactionId: walletDeposits.transactionId,
  screenshotMime: walletDeposits.screenshotMime,
  status: walletDeposits.status,
  rejectionReason: walletDeposits.rejectionReason,
  reviewedBy: walletDeposits.reviewedBy,
  reviewedAt: walletDeposits.reviewedAt,
  createdAt: walletDeposits.createdAt,
  updatedAt: walletDeposits.updatedAt,
  hasScreenshot: sql<boolean>`${walletDeposits.screenshot} is not null`,
};

/**
 * Nati Wallet. Members send money to the Telebirr or CBE account, claim it
 * with a transaction id or screenshot, and an admin approves the claim. The
 * balance pays for tickets. The balance only ever changes in the same
 * transaction as a wallet_ledger row, and unique indexes on the ledger make
 * every credit and debit happen at most once.
 */
@Injectable()
export class WalletService {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly notifications: NotificationsService,
    private readonly alerts: DepositAlerts,
  ) {}

  async balanceMinor(userId: string, db: Database | Tx = this.db): Promise<number> {
    const [row] = await db.select({ b: users.walletBalanceMinor }).from(users).where(eq(users.id, userId));
    return row?.b ?? 0;
  }

  async summary(userId: string) {
    const [balance, deposits, entries] = await Promise.all([
      this.balanceMinor(userId),
      this.db
        .select(depositColumns)
        .from(walletDeposits)
        .where(eq(walletDeposits.userId, userId))
        .orderBy(desc(walletDeposits.createdAt))
        .limit(50),
      this.db
        .select()
        .from(walletLedger)
        .where(eq(walletLedger.userId, userId))
        .orderBy(desc(walletLedger.createdAt))
        .limit(50),
    ]);
    return {
      balanceEtb: etb(balance),
      accounts: depositAccounts(),
      minDepositEtb: MIN_DEPOSIT_ETB,
      maxDepositEtb: MAX_DEPOSIT_ETB,
      deposits: deposits.map(toDepositDto),
      transactions: entries.map(toLedgerDto),
    };
  }

  // ------------------------------------------------------------------ deposits

  async createDeposit(userId: string, input: NewDeposit) {
    const transactionId = input.transactionId?.trim() || undefined;
    if (!transactionId && !input.screenshot) {
      throw appError(HttpStatus.BAD_REQUEST, 'PROOF_REQUIRED', 'Add the transaction ID or a screenshot of the transfer.');
    }
    if (!Number.isFinite(input.amountEtb) || input.amountEtb < MIN_DEPOSIT_ETB || input.amountEtb > MAX_DEPOSIT_ETB) {
      throw appError(
        HttpStatus.BAD_REQUEST,
        'INVALID_DEPOSIT_AMOUNT',
        `Enter an amount from ${MIN_DEPOSIT_ETB} to ${MAX_DEPOSIT_ETB.toLocaleString('en-US')} ETB.`,
      );
    }
    const amountMinor = Math.round(input.amountEtb * 100);
    const [{ pending }] = await this.db
      .select({ pending: count() })
      .from(walletDeposits)
      .where(and(eq(walletDeposits.userId, userId), eq(walletDeposits.status, 'pending')));
    if (pending >= MAX_PENDING_DEPOSITS) {
      throw appError(HttpStatus.TOO_MANY_REQUESTS, 'TOO_MANY_PENDING_DEPOSITS', 'You already have deposits waiting for review.', {
        recoveryHint: 'Wait until they are approved, then add more.',
      });
    }
    try {
      const [row] = await this.db
        .insert(walletDeposits)
        .values({
          id: newId('dep'),
          userId,
          channel: input.channel,
          amountMinor,
          transactionId: transactionId ?? null,
          screenshot: input.screenshot?.data ?? null,
          screenshotMime: input.screenshot?.mime ?? null,
        })
        .returning(depositColumns);
      // Awaited: a serverless function may be frozen as soon as it answers.
      await this.alertAdmins(row, input.screenshot);
      return toDepositDto(row);
    } catch (error) {
      if (isUniqueViolation(error)) {
        throw appError(HttpStatus.CONFLICT, 'DUPLICATE_TRANSACTION', 'This transaction ID was already submitted.', {
          recoveryHint: 'Check the ID on your Telebirr or CBE receipt.',
        });
      }
      throw error;
    }
  }

  private async alertAdmins(row: Omit<WalletDepositRow, 'screenshot'>, screenshot?: Screenshot) {
    if (!this.alerts.enabled) return;
    try {
      const [member] = await this.db
        .select({ name: users.fullName, phone: users.phoneE164 })
        .from(users)
        .where(eq(users.id, row.userId));
      await this.alerts.send({
        depositId: row.id,
        channel: row.channel,
        amountEtb: etb(row.amountMinor),
        transactionId: row.transactionId,
        memberName: member?.name ?? null,
        memberPhone: member?.phone ?? null,
        screenshot,
      });
    } catch {
      // The deposit is saved; a missed alert still shows in the admin list.
    }
  }

  async listDeposits(q: { status?: WalletDepositRow['status']; q?: string; page: number; pageSize: number }) {
    const filters: SQL[] = [];
    if (q.status) filters.push(eq(walletDeposits.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(
        or(
          ilike(walletDeposits.transactionId, like),
          ilike(users.fullName, like),
          ilike(users.phoneE164, like),
          eq(walletDeposits.id, q.q),
        )!,
      );
    }
    const where = filters.length ? and(...filters) : undefined;
    const [rows, [{ total }]] = await Promise.all([
      this.db
        .select({
          d: depositColumns,
          userName: users.fullName,
          userPhone: users.phoneE164,
          userBalanceMinor: users.walletBalanceMinor,
        })
        .from(walletDeposits)
        .innerJoin(users, eq(users.id, walletDeposits.userId))
        .where(where)
        .orderBy(desc(walletDeposits.createdAt))
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db
        .select({ total: count() })
        .from(walletDeposits)
        .innerJoin(users, eq(users.id, walletDeposits.userId))
        .where(where),
    ]);
    const page: Page<unknown> = {
      items: rows.map((r) => ({
        ...toDepositDto(r.d),
        userId: r.d.userId,
        userName: r.userName,
        userPhone: r.userPhone,
        userBalanceEtb: etb(r.userBalanceMinor),
      })),
      total,
      page: q.page,
      pageSize: q.pageSize,
    };
    return page;
  }

  async pendingCount(): Promise<number> {
    const [{ n }] = await this.db.select({ n: count() }).from(walletDeposits).where(eq(walletDeposits.status, 'pending'));
    return n;
  }

  async screenshot(depositId: string): Promise<Screenshot> {
    const [row] = await this.db
      .select({ data: walletDeposits.screenshot, mime: walletDeposits.screenshotMime })
      .from(walletDeposits)
      .where(eq(walletDeposits.id, depositId));
    if (!row?.data) throw appError(HttpStatus.NOT_FOUND, 'SCREENSHOT_NOT_FOUND', 'This deposit has no screenshot.');
    return { data: Buffer.from(row.data), mime: row.mime ?? 'image/jpeg' };
  }

  /** Admin: the transfer arrived. Credits `amountEtb` (default: the claimed amount). */
  async approve(depositId: string, adminId: string, amountEtb?: number) {
    return this.db.transaction(async (tx) => {
      const deposit = await this.lockPending(tx, depositId);
      const creditMinor = amountEtb === undefined ? deposit.amountMinor : Math.round(amountEtb * 100);
      if (!(creditMinor > 0) || creditMinor > MAX_DEPOSIT_ETB * 100) {
        throw appError(HttpStatus.BAD_REQUEST, 'INVALID_DEPOSIT_AMOUNT', 'Enter the amount that arrived, above 0 ETB.');
      }
      const [updated] = await tx
        .update(walletDeposits)
        .set({ status: 'approved', approvedAmountMinor: creditMinor, reviewedBy: adminId, reviewedAt: new Date() })
        .where(eq(walletDeposits.id, depositId))
        .returning(depositColumns);
      const channel = deposit.channel === 'cbe' ? 'CBE' : 'Telebirr';
      const balance = await this.move(tx, deposit.userId, creditMinor, {
        kind: 'deposit',
        depositId,
        note: `${channel} deposit`,
      });
      await this.notifications.notify(
        [
          {
            userId: deposit.userId,
            type: 'payment_success',
            title: `Wallet topped up: ${etb(creditMinor)} ETB`,
            body:
              `Your ${channel} deposit was approved. Wallet balance: ${etb(balance)} ETB.` +
              (creditMinor !== deposit.amountMinor ? ` (You entered ${etb(deposit.amountMinor)} ETB; ${etb(creditMinor)} ETB arrived.)` : ''),
          },
        ],
        tx,
      );
      return toDepositDto(updated);
    });
  }

  async reject(depositId: string, adminId: string, reason: string) {
    return this.db.transaction(async (tx) => {
      const deposit = await this.lockPending(tx, depositId);
      const [updated] = await tx
        .update(walletDeposits)
        .set({ status: 'rejected', rejectionReason: reason, reviewedBy: adminId, reviewedAt: new Date() })
        .where(eq(walletDeposits.id, depositId))
        .returning(depositColumns);
      await this.notifications.notify(
        [
          {
            userId: deposit.userId,
            type: 'payment_success',
            title: 'Deposit not approved',
            body: `Your ${etb(deposit.amountMinor)} ETB deposit was not approved: ${reason}`,
          },
        ],
        tx,
      );
      return toDepositDto(updated);
    });
  }

  private async lockPending(tx: Tx, depositId: string) {
    const [deposit] = await tx
      .select({ userId: walletDeposits.userId, amountMinor: walletDeposits.amountMinor, channel: walletDeposits.channel, status: walletDeposits.status })
      .from(walletDeposits)
      .where(eq(walletDeposits.id, depositId))
      .for('update');
    if (!deposit) throw appError(HttpStatus.NOT_FOUND, 'DEPOSIT_NOT_FOUND', 'Deposit not found.');
    if (deposit.status !== 'pending') {
      throw appError(HttpStatus.CONFLICT, 'DEPOSIT_ALREADY_REVIEWED', `This deposit was already ${deposit.status}.`);
    }
    return deposit;
  }

  // ------------------------------------------------------------- ticket orders

  /**
   * Pays a ticket order from the wallet, inside the caller's transaction.
   * Throws INSUFFICIENT_WALLET_BALANCE (and changes nothing) when the balance
   * is too low. Charging the same order twice is impossible: the ledger allows
   * one ticket_purchase row per order.
   */
  async debitForOrder(tx: Tx, intent: PaymentIntentRow, note: string): Promise<number> {
    return this.move(tx, intent.userId, -intent.amountMinor, { kind: 'ticket_purchase', paymentIntentId: intent.id, note });
  }

  /** Returns a wallet-paid order's money to the wallet; no-op for other methods or if already refunded. */
  async refundOrder(tx: Tx, intent: Pick<PaymentIntentRow, 'id' | 'userId' | 'method' | 'amountMinor'>, note: string) {
    if (intent.method !== 'wallet' || intent.amountMinor <= 0) return;
    const [charged] = await tx
      .select({ id: walletLedger.id })
      .from(walletLedger)
      .where(and(eq(walletLedger.paymentIntentId, intent.id), eq(walletLedger.kind, 'ticket_purchase')));
    if (!charged) return;
    const [refunded] = await tx
      .select({ id: walletLedger.id })
      .from(walletLedger)
      .where(and(eq(walletLedger.paymentIntentId, intent.id), eq(walletLedger.kind, 'refund')));
    if (refunded) return;
    await this.move(tx, intent.userId, intent.amountMinor, { kind: 'refund', paymentIntentId: intent.id, note });
  }

  /** Changes the balance and writes the matching ledger row. Returns the new balance. */
  private async move(
    tx: Tx,
    userId: string,
    deltaMinor: number,
    entry: { kind: WalletLedgerRow['kind']; depositId?: string; paymentIntentId?: string; note: string },
  ): Promise<number> {
    const [row] = await tx
      .update(users)
      .set({ walletBalanceMinor: sql`${users.walletBalanceMinor} + ${deltaMinor}` })
      .where(and(eq(users.id, userId), sql`${users.walletBalanceMinor} + ${deltaMinor} >= 0`))
      .returning({ balance: users.walletBalanceMinor });
    if (!row) {
      const have = await this.balanceMinor(userId, tx);
      throw appError(HttpStatus.PAYMENT_REQUIRED, 'INSUFFICIENT_WALLET_BALANCE', 'Your wallet balance is too low for this order.', {
        recoveryHint: `You have ${etb(have)} ETB and need ${etb(-deltaMinor)} ETB. Add money to your wallet, then try again.`,
        balanceEtb: etb(have),
        requiredEtb: etb(-deltaMinor),
      });
    }
    await tx.insert(walletLedger).values({
      id: newId('wlt'),
      userId,
      kind: entry.kind,
      deltaMinor,
      balanceAfterMinor: row.balance,
      depositId: entry.depositId ?? null,
      paymentIntentId: entry.paymentIntentId ?? null,
      note: entry.note,
    });
    return row.balance;
  }
}
