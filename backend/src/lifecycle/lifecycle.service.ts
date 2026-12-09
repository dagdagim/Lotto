import { Injectable, Logger } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { Interval } from '@nestjs/schedule';
import { and, asc, eq, gt, isNull, lte, ne, sql } from 'drizzle-orm';
import { publicWinnerLabel } from '../common/dto.js';
import { newId } from '../common/ids.js';
import { canonicalAmount } from '../common/money.js';
import type { Database } from '../db/database.js';
import { auctions, bidEntries, users, winners, type AuctionRow } from '../db/schema.js';
import { NotificationsService, type NewNotification } from '../notifications/notifications.service.js';

const CLOSING_SOON_WINDOW_MS = 3 * 3600 * 1000;

/**
 * Moves auctions through their lifecycle on a timer:
 * upcoming -> live when opens_at passes; live -> completed (settled) when
 * closes_at passes; the next queued Super Bid goes live when none is.
 * Every step locks the rows it changes, so running several instances is safe.
 */
@Injectable()
export class LifecycleService {
  private readonly logger = new Logger(LifecycleService.name);
  private running = false;

  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly notifications: NotificationsService,
  ) {}

  @Interval('auction-lifecycle', 10_000)
  async tick(): Promise<void> {
    if (process.env.DISABLE_SCHEDULER === 'true') return;
    await this.runOnce();
  }

  /**
   * One lifecycle pass. Serverless hosts (no long-lived timer) call this from
   * incoming requests instead; see serverless.ts.
   */
  async runOnce(): Promise<void> {
    if (this.running) return;
    this.running = true;
    try {
      await this.openDueAuctions();
      await this.settleDueAuctions();
      await this.promoteSuperBidQueue();
      await this.sendClosingSoonAlerts();
    } catch (error) {
      this.logger.error('Lifecycle tick failed', error as Error);
    } finally {
      this.running = false;
    }
  }

  async openDueAuctions(): Promise<number> {
    const opened = await this.db
      .update(auctions)
      .set({ status: 'live' })
      .where(and(eq(auctions.status, 'upcoming'), lte(auctions.opensAt, new Date())))
      .returning({ id: auctions.id });
    if (opened.length) this.logger.log(`Opened ${opened.length} auction(s)`);
    return opened.length;
  }

  async settleDueAuctions(): Promise<number> {
    const due = await this.db
      .select({ id: auctions.id })
      .from(auctions)
      .where(and(eq(auctions.status, 'live'), lte(auctions.closesAt, new Date())));
    for (const { id } of due) {
      await this.settle(id);
    }
    return due.length;
  }

  /**
   * Settles one auction: the lowest amount submitted exactly once wins.
   * `force` closes it now even if closes_at is in the future (admin action).
   */
  async settle(auctionId: string, force = false): Promise<AuctionRow | null> {
    const result = await this.db.transaction(async (tx) => {
      const [auction] = await tx.select().from(auctions).where(eq(auctions.id, auctionId)).for('update');
      const now = new Date();
      if (!auction || auction.status !== 'live') return null;
      if (!force && auction.closesAt > now) return null;
      const closedAt = force ? now : auction.closesAt;

      const [lowestUnique] = await tx
        .select({ amount: bidEntries.amount })
        .from(bidEntries)
        .where(eq(bidEntries.auctionId, auction.id))
        .groupBy(bidEntries.amount)
        .having(sql`count(*) = 1`)
        .orderBy(asc(bidEntries.amount))
        .limit(1);

      const participants = await tx
        .selectDistinct({ userId: bidEntries.userId })
        .from(bidEntries)
        .where(eq(bidEntries.auctionId, auction.id));

      const notes: NewNotification[] = [];
      let summary: string;

      if (lowestUnique) {
        const [winning] = await tx
          .select({ bid: bidEntries, user: users })
          .from(bidEntries)
          .innerJoin(users, eq(users.id, bidEntries.userId))
          .where(and(eq(bidEntries.auctionId, auction.id), eq(bidEntries.amount, lowestUnique.amount)));
        const amount = canonicalAmount(lowestUnique.amount);

        await tx.update(bidEntries).set({ status: 'won', statusUpdatedAt: now }).where(eq(bidEntries.id, winning.bid.id));
        await tx
          .update(bidEntries)
          .set({ status: 'not_won', statusUpdatedAt: now })
          .where(and(eq(bidEntries.auctionId, auction.id), ne(bidEntries.id, winning.bid.id)));
        await tx.insert(winners).values({
          id: newId('win'),
          auctionId: auction.id,
          bidEntryId: winning.bid.id,
          userId: winning.user.id,
          winningAmount: lowestUnique.amount,
          winnerDisplayLabel: publicWinnerLabel(winning.user.fullName),
          winnerCity: winning.user.city,
          publicConsent: winning.user.winnerPublicConsent,
          totalVerifiedEntries: auction.ticketsIssued,
          closedAt,
        });
        summary = `Settled at ${amount} ETB • Audit pending`;
        notes.push({
          userId: winning.user.id,
          type: 'winner_announced',
          title: `You hold the winning bid: ${auction.title}`,
          body: `Your ${amount} ETB bid was the lowest unique bid on ${auction.lotCode}. Our team will contact you after the official audit.`,
          auctionId: auction.id,
        });
        for (const p of participants) {
          if (p.userId === winning.user.id) continue;
          notes.push({
            userId: p.userId,
            type: 'results_available',
            title: `Results ready: ${auction.title}`,
            body: `${auction.lotCode} closed. The winning lowest unique bid was ${amount} ETB.`,
            auctionId: auction.id,
          });
        }
      } else {
        await tx
          .update(bidEntries)
          .set({ status: 'closed_no_winner', statusUpdatedAt: now })
          .where(eq(bidEntries.auctionId, auction.id));
        summary = 'Closed • No unique lowest bid';
        for (const p of participants) {
          notes.push({
            userId: p.userId,
            type: 'results_available',
            title: `Results ready: ${auction.title}`,
            body: `${auction.lotCode} closed without any bid amount submitted exactly once, so no winner was declared.`,
            auctionId: auction.id,
          });
        }
      }

      const [settled] = await tx
        .update(auctions)
        .set({ status: 'completed', closesAt: closedAt, settledAt: now, winnerSummaryText: summary, isAdminFlash: false })
        .where(eq(auctions.id, auction.id))
        .returning();
      await this.notifications.notify(notes, tx);
      return settled;
    });
    if (result) this.logger.log(`Settled ${result.lotCode}: ${result.winnerSummaryText}`);
    return result;
  }

  /** Publishes the next queued Super Bid when no Super Bid is live. */
  async promoteSuperBidQueue(): Promise<AuctionRow | null> {
    return this.db.transaction(async (tx) => {
      await tx.execute(sql`select pg_advisory_xact_lock(hashtext('nati:super-bid-queue'))`);
      const [live] = await tx
        .select({ id: auctions.id })
        .from(auctions)
        .where(and(eq(auctions.isSuperBid, true), eq(auctions.status, 'live')))
        .limit(1);
      if (live) return null;
      const [next] = await tx
        .select()
        .from(auctions)
        .where(eq(auctions.status, 'queued'))
        .orderBy(sql`${auctions.queuePosition} asc nulls last`, asc(auctions.createdAt))
        .limit(1);
      if (!next) return null;
      const now = new Date();
      const runMinutes = next.superRunMinutes ?? Math.max(60, Math.round((next.closesAt.getTime() - next.opensAt.getTime()) / 60000));
      const [promoted] = await tx
        .update(auctions)
        .set({
          status: 'live',
          opensAt: now,
          closesAt: new Date(now.getTime() + runMinutes * 60000),
          createdAt: now,
          queuePosition: null,
        })
        .where(eq(auctions.id, next.id))
        .returning();
      this.logger.log(`Super Bid ${promoted.lotCode} is now live`);
      return promoted;
    });
  }

  async sendClosingSoonAlerts(): Promise<void> {
    const now = new Date();
    const due = await this.db
      .update(auctions)
      .set({ closingSoonNotifiedAt: now })
      .where(
        and(
          eq(auctions.status, 'live'),
          isNull(auctions.closingSoonNotifiedAt),
          gt(auctions.closesAt, now),
          lte(auctions.closesAt, new Date(now.getTime() + CLOSING_SOON_WINDOW_MS)),
        ),
      )
      .returning();
    for (const auction of due) {
      const participants = await this.db
        .selectDistinct({ userId: bidEntries.userId })
        .from(bidEntries)
        .innerJoin(users, eq(users.id, bidEntries.userId))
        .where(and(eq(bidEntries.auctionId, auction.id), eq(users.notifyClosingSoon, true)));
      await this.notifications.notify(
        participants.map((p) => ({
          userId: p.userId,
          type: 'auction_closing_soon' as const,
          title: `Closing Soon: ${auction.title}`,
          body: `Less than 3 hours left before bid finalization on ${auction.lotCode}.`,
          auctionId: auction.id,
        })),
      );
    }
  }
}
