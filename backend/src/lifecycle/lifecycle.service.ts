import { Injectable, Logger } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { Interval } from '@nestjs/schedule';
import { and, asc, eq, gt, inArray, isNull, lt, lte, ne, or, sql } from 'drizzle-orm';
import { publicWinnerLabel } from '../common/dto.js';
import { newId } from '../common/ids.js';
import { canonicalAmount } from '../common/money.js';
import { maskPhone } from '../common/phone.js';
import type { Database } from '../db/database.js';
import { auctions, bidEntries, users, winners, type AuctionRow } from '../db/schema.js';
import { NotificationsService, type NewNotification } from '../notifications/notifications.service.js';
import { PushDispatcher } from '../notifications/push-dispatcher.js';
import { REMINDER_STAGES, reminderStageFor, reminderText } from './reminders.js';
import { WakeupScheduler } from './wakeup-scheduler.js';

/** Reminder stage already reached by a lot's closing time, in SQL (for a single UPDATE). */
const currentStageSql = sql.join(
  [
    sql`case`,
    ...[...REMINDER_STAGES.entries()]
      .reverse()
      // Constants, inlined so Postgres types the result as an integer.
      .map(([index, { beforeCloseMs }]) => sql`when ${auctions.closesAt} <= now() + ${sql.raw(`interval '${beforeCloseMs / 1000} seconds'`)} then ${sql.raw(String(index))}`),
    sql`end`,
  ],
  sql` `,
);

const ADDIS_TIME = new Intl.DateTimeFormat('en-GB', {
  timeZone: 'Africa/Addis_Ababa',
  weekday: 'short',
  day: 'numeric',
  month: 'short',
  hour: '2-digit',
  minute: '2-digit',
});

/**
 * Moves auctions through their lifecycle on a timer:
 * upcoming -> live when opens_at passes; live -> completed (settled) when
 * closes_at passes; the next queued Super Bid goes live when none is.
 * Along the way it tells members about new prizes, sends the closing
 * reminders (REMINDER_STAGES) and announces winners.
 * Every step locks or conditionally updates the rows it changes, so running
 * several instances is safe.
 */
@Injectable()
export class LifecycleService {
  private readonly logger = new Logger(LifecycleService.name);
  private running = false;

  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly notifications: NotificationsService,
    private readonly push: PushDispatcher,
    private readonly wakeups: WakeupScheduler,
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
      await this.announceNewAuctions();
      await this.sendClosingReminders();
      // Notes were written inside committed transactions: push them now.
      await this.push.dispatchPending();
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
    let announcement: { winnerId: string; participants: Set<string>; amount: string } | null = null;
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
        announcement = { winnerId: winning.user.id, participants: new Set(participants.map((p) => p.userId)), amount };
        notes.push({
          userId: winning.user.id,
          type: 'winner_announced',
          title: `You hold the winning bid: ${auction.title}`,
          body: `Your ${amount} ETB bid was the lowest unique bid on ${auction.lotCode}. Our team will contact you after the official audit.`,
          auctionId: auction.id,
        });
        // Players of this lot learn the winning number and who holds it; the
        // phone is masked so it can be recognised but not dialled.
        const winnerLine = `Winner: ${publicWinnerLabel(winning.user.fullName)} (${maskPhone(winning.user.phoneE164)}).`;
        for (const p of participants) {
          if (p.userId === winning.user.id) continue;
          notes.push({
            userId: p.userId,
            type: 'results_available',
            title: `Winning number ${amount} ETB: ${auction.title}`,
            body: `${auction.lotCode} closed. The winning number (lowest unique bid) is ${amount} ETB. ${winnerLine}`,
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
    if (result && announcement) await this.announceWinner(result, announcement);
    return result;
  }

  /** Tells every other member (winner news on) who didn't enter that the lot has a winner. */
  private async announceWinner(
    lot: AuctionRow,
    { winnerId, participants, amount }: { winnerId: string; participants: Set<string>; amount: string },
  ): Promise<void> {
    const recipients = (await this.memberIds({ winners: true })).filter((id) => id !== winnerId && !participants.has(id));
    await this.notifications.broadcast(
      {
        type: 'winner_announced',
        title: `Winner announced: ${lot.title}`,
        body: `${lot.lotCode} has a winner! The lowest unique bid was ${amount} ETB. New prizes are open now.`,
        auctionId: lot.id,
      },
      recipients,
    );
  }

  /** Publishes the next queued Super Bid when no Super Bid is live. */
  async promoteSuperBidQueue(): Promise<AuctionRow | null> {
    const promoted = await this.db.transaction(async (tx) => {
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
    if (promoted) await this.wakeups.scheduleFor(promoted);
    return promoted;
  }

  /**
   * Tells every active member about lots that just went public (published,
   * scheduled or promoted from the Super Bid queue). A lot that goes live
   * already inside a reminder window is marked as reminded for it, so the
   * new-prize notice isn't followed at once by a reminder.
   */
  async announceNewAuctions(): Promise<AuctionRow[]> {
    const fresh = await this.db
      .update(auctions)
      .set({
        announcedAt: sql`now()`,
        reminderStage: sql`(case when ${auctions.status} = 'live' then ${currentStageSql} end)::smallint`,
      })
      .where(and(inArray(auctions.status, ['upcoming', 'live']), isNull(auctions.announcedAt)))
      .returning();
    if (fresh.length === 0) return fresh;
    const recipients = await this.memberIds({});
    for (const lot of fresh) {
      const entry = `${lot.ticketPriceMinor / 100} ETB entry`;
      const when =
        lot.status === 'live'
          ? `Open now, closes ${ADDIS_TIME.format(lot.closesAt)}`
          : `Opens ${ADDIS_TIME.format(lot.opensAt)}`;
      await this.notifications.broadcast(
        {
          type: 'new_auction',
          title: `New prize: ${lot.title}`,
          body: `${lot.lotCode} · ${entry} · ${when}. Pick the lowest amount nobody else picks.`,
          auctionId: lot.id,
        },
        recipients,
      );
    }
    this.logger.log(`Announced ${fresh.length} new lot(s)`);
    return fresh;
  }

  /** Sends each live lot's next closing reminder once its moment arrives (see reminders.ts). */
  async sendClosingReminders(): Promise<void> {
    const now = new Date();
    const horizon = new Date(now.getTime() + REMINDER_STAGES[0].beforeCloseMs + 60_000);
    const live = await this.db
      .select()
      .from(auctions)
      .where(and(eq(auctions.status, 'live'), gt(auctions.closesAt, now), lte(auctions.closesAt, horizon)));
    let recipients: string[] | null = null;
    for (const lot of live) {
      const stage = reminderStageFor(lot.closesAt.getTime() - now.getTime());
      if (stage < 0 || (lot.reminderStage ?? -1) >= stage) continue;
      // Claim the stage first, so concurrent passes never send it twice.
      const [claimed] = await this.db
        .update(auctions)
        .set({ reminderStage: stage })
        .where(and(eq(auctions.id, lot.id), or(isNull(auctions.reminderStage), lt(auctions.reminderStage, stage))))
        .returning({ id: auctions.id });
      if (!claimed) continue;
      recipients ??= await this.memberIds({ closingSoon: true });
      await this.notifications.broadcast({ type: 'auction_closing_soon', ...reminderText(stage, lot), auctionId: lot.id }, recipients);
    }
  }

  /**
   * After an admin creates, publishes or edits a lot: announce it if it just
   * went public, and book wake-ups for its new times.
   */
  async afterLotChanged(auctionId: string): Promise<void> {
    // The admin's change is already saved: a notification problem must not fail it
    // (the next lifecycle pass retries the announcement).
    try {
      await this.announceNewAuctions();
      const [lot] = await this.db.select().from(auctions).where(eq(auctions.id, auctionId));
      if (lot) await this.wakeups.scheduleFor(lot);
    } catch (error) {
      this.logger.error(`Announcing or scheduling ${auctionId} failed`, error as Error);
    }
  }

  /** Every active member, optionally only those with a notification preference on. */
  private async memberIds(only: { closingSoon?: boolean; winners?: boolean }): Promise<string[]> {
    const rows = await this.db
      .select({ id: users.id })
      .from(users)
      .where(
        and(
          eq(users.status, 'active'),
          only.closingSoon ? eq(users.notifyClosingSoon, true) : undefined,
          only.winners ? eq(users.notifyWinners, true) : undefined,
        ),
      );
    return rows.map((r) => r.id);
  }
}
