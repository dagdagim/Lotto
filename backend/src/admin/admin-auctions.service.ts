import { HttpStatus, Injectable, NotFoundException } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, asc, count, desc, eq, ilike, inArray, or, sql, type SQL } from 'drizzle-orm';
import { camel, snake, toAdminAuctionDto } from '../common/dto.js';
import { appError, isUniqueViolation } from '../common/errors.js';
import { newId } from '../common/ids.js';
import { canonicalAmount, ticketPriceLabel } from '../common/money.js';
import type { Database } from '../db/database.js';
import {
  auctions,
  auctionCategories,
  bidEntries,
  paymentIntents,
  tickets,
  users,
  type AuctionRow,
  type ProductSpec,
} from '../db/schema.js';
import { LifecycleService } from '../lifecycle/lifecycle.service.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { WalletService } from '../wallet/wallet.service.js';

export type AuctionInput = {
  title: string;
  subtitle: string;
  description: string;
  category: string;
  retailValueEtb: number;
  ticketPriceEtb: number;
  images: string[];
  condition: string;
  warrantySummary: string;
  specs: ProductSpec[];
  opensAt: Date;
  closesAt: Date;
  isFeatured: boolean;
  isSuperBid: boolean;
  superRunMinutes?: number;
};

export type PublishMode = 'draft' | 'schedule' | 'queue';

export function auctionCategorySlug(name: string): string {
  const asciiSlug = name
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
  if (asciiSlug) return asciiSlug;
  return name
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[^\p{L}\p{M}\p{N}]+/gu, '_')
    .replace(/^_+|_+$/g, '');
}

@Injectable()
export class AdminAuctionsService {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly lifecycle: LifecycleService,
    private readonly notifications: NotificationsService,
    private readonly wallet: WalletService,
  ) {}

  async list(q: { status?: AuctionRow['status']; q?: string }) {
    const filters: SQL[] = [];
    if (q.status) filters.push(eq(auctions.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(or(ilike(auctions.title, like), ilike(auctions.lotCode, like))!);
    }
    const rows = await this.db
      .select()
      .from(auctions)
      .where(filters.length ? and(...filters) : undefined)
      .orderBy(desc(auctions.updatedAt))
      .limit(300);
    return rows.map(toAdminAuctionDto);
  }

  async listCategories() {
    const rows = await this.db.select().from(auctionCategories).orderBy(asc(auctionCategories.name));
    return rows.map(({ slug, name }) => ({ slug: camel(slug), name }));
  }

  async createCategory(name: string) {
    const slug = auctionCategorySlug(name);
    if (!slug || slug === 'all') {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_CATEGORY', 'Use a category name containing letters or numbers other than All.');
    }

    try {
      const [row] = await this.db.insert(auctionCategories).values({ slug, name }).returning();
      return { slug: camel(row.slug), name: row.name };
    } catch (error) {
      if (isUniqueViolation(error)) {
        throw appError(HttpStatus.CONFLICT, 'CATEGORY_EXISTS', 'A category with this name already exists.');
      }
      throw error;
    }
  }

  private async categorySlug(category: string) {
    const slug = snake(category);
    const [found] = await this.db
      .select({ slug: auctionCategories.slug })
      .from(auctionCategories)
      .where(eq(auctionCategories.slug, slug))
      .limit(1);
    if (!found) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_CATEGORY', 'Choose an existing auction category.');
    }
    return found.slug;
  }

  async get(id: string) {
    const [row] = await this.db.select().from(auctions).where(eq(auctions.id, id)).limit(1);
    if (!row) throw new NotFoundException('Auction not found');
    return row;
  }

  /** Detail with private stats an admin may see (never exposed to customers). */
  async detail(id: string) {
    const auction = await this.get(id);
    const [distribution, recentBids, [revenue]] = await Promise.all([
      this.db
        .select({ amount: bidEntries.amount, count: count() })
        .from(bidEntries)
        .where(eq(bidEntries.auctionId, id))
        .groupBy(bidEntries.amount)
        .orderBy(asc(bidEntries.amount))
        .limit(300),
      this.db
        .select({
          id: bidEntries.id,
          amount: bidEntries.amount,
          status: bidEntries.status,
          createdAt: bidEntries.createdAt,
          ticketReference: tickets.reference,
          userId: users.id,
          userName: users.fullName,
          userPhone: users.phoneE164,
        })
        .from(bidEntries)
        .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
        .innerJoin(users, eq(users.id, bidEntries.userId))
        .where(eq(bidEntries.auctionId, id))
        .orderBy(desc(bidEntries.createdAt))
        .limit(50),
      this.db
        .select({ verifiedMinor: sql<number>`coalesce(sum(${paymentIntents.amountMinor}), 0)::int` })
        .from(paymentIntents)
        .where(and(eq(paymentIntents.auctionId, id), eq(paymentIntents.status, 'verified'))),
    ]);
    const lowestUnique = distribution.find((d) => d.count === 1);
    return {
      auction: toAdminAuctionDto(auction),
      stats: {
        revenueEtb: revenue.verifiedMinor / 100,
        distinctAmounts: distribution.length,
        uniqueAmounts: distribution.filter((d) => d.count === 1).length,
        currentLowestUnique: lowestUnique ? canonicalAmount(lowestUnique.amount) : null,
      },
      distribution: distribution.map((d) => ({ amount: canonicalAmount(d.amount), count: d.count })),
      recentBids: recentBids.map((b) => ({
        ...b,
        amount: canonicalAmount(b.amount),
        status: b.status.toUpperCase(),
      })),
    };
  }

  private assertWindow(opensAt: Date, closesAt: Date) {
    if (closesAt <= opensAt) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_WINDOW', 'Closing time must be after opening time.');
    }
  }

  private async nextQueuePosition(): Promise<number> {
    const [{ max }] = await this.db
      .select({ max: sql<number>`coalesce(max(${auctions.queuePosition}), 0)::int` })
      .from(auctions)
      .where(eq(auctions.status, 'queued'));
    return max + 1;
  }

  private async statusFor(mode: PublishMode, input: { isSuperBid: boolean; opensAt: Date }) {
    if (mode === 'draft') return { status: 'draft' as const, queuePosition: null };
    if (mode === 'queue') {
      if (!input.isSuperBid) {
        throw appError(HttpStatus.BAD_REQUEST, 'NOT_SUPER_BID', 'Only Super Bid lots can join the Super Bid queue.');
      }
      return { status: 'queued' as const, queuePosition: await this.nextQueuePosition() };
    }
    return {
      status: input.opensAt <= new Date() ? ('live' as const) : ('upcoming' as const),
      queuePosition: null,
    };
  }

  async create(input: AuctionInput, mode: PublishMode) {
    this.assertWindow(input.opensAt, input.closesAt);
    const category = await this.categorySlug(input.category);
    const { status, queuePosition } = await this.statusFor(mode, input);
    const [{ n }] = await this.db
      .execute<{ n: string }>(sql`select nextval('lot_ref_seq') as n`)
      .then((r) => r.rows);
    const runMinutes =
      input.superRunMinutes ?? Math.round((input.closesAt.getTime() - input.opensAt.getTime()) / 60000);
    const [row] = await this.db
      .insert(auctions)
      .values({
        id: newId('auc'),
        lotCode: `LOT-${new Date().getFullYear()}-${String(n).padStart(3, '0')}`,
        title: input.title,
        subtitle: input.subtitle,
        description: input.description,
        category,
        status,
        retailValueEtb: input.retailValueEtb,
        ticketPriceMinor: input.ticketPriceEtb * 100,
        images: input.images,
        condition: input.condition,
        warrantySummary: input.warrantySummary,
        specs: input.specs,
        opensAt: input.opensAt,
        closesAt: input.closesAt,
        isFeatured: input.isFeatured,
        isSuperBid: input.isSuperBid,
        superRunMinutes: input.isSuperBid ? runMinutes : null,
        queuePosition,
      })
      .returning();
    if (status === 'queued') await this.lifecycle.promoteSuperBidQueue();
    await this.lifecycle.afterLotChanged(row.id);
    return toAdminAuctionDto(await this.get(row.id));
  }

  async update(id: string, input: Partial<AuctionInput>) {
    const current = await this.get(id);
    if (current.status === 'completed' || current.status === 'cancelled') {
      throw appError(HttpStatus.CONFLICT, 'AUCTION_FINAL', 'Completed or cancelled auctions cannot be edited.');
    }
    const hasTickets = current.ticketsIssued > 0;
    if (
      hasTickets &&
      (input.retailValueEtb !== undefined || input.category !== undefined || input.opensAt !== undefined)
    ) {
      throw appError(
        HttpStatus.CONFLICT,
        'AUCTION_HAS_TICKETS',
        'Value, category and opening time are locked once tickets are issued.',
      );
    }
    const priceChanges =
      input.ticketPriceEtb !== undefined && input.ticketPriceEtb * 100 !== current.ticketPriceMinor;
    if (priceChanges && (hasTickets || (await this.hasPayments(id)))) {
      // Everyone in one draw pays the same price.
      throw appError(
        HttpStatus.CONFLICT,
        'TICKET_PRICE_LOCKED',
        'The ticket price is locked once someone has paid for this auction.',
      );
    }
    this.assertWindow(input.opensAt ?? current.opensAt, input.closesAt ?? current.closesAt);
    const category = input.category ? await this.categorySlug(input.category) : undefined;
    const changes: Partial<typeof auctions.$inferInsert> = {
      title: input.title,
      subtitle: input.subtitle,
      description: input.description,
      category,
      retailValueEtb: input.retailValueEtb,
      ticketPriceMinor: priceChanges ? input.ticketPriceEtb! * 100 : undefined,
      images: input.images,
      condition: input.condition,
      warrantySummary: input.warrantySummary,
      specs: input.specs,
      opensAt: input.opensAt,
      closesAt: input.closesAt,
      isFeatured: input.isFeatured,
      isSuperBid: input.isSuperBid,
      superRunMinutes: input.superRunMinutes,
    };
    if (current.status === 'upcoming' && input.opensAt && input.opensAt <= new Date()) changes.status = 'live';
    if (current.status === 'live' && input.closesAt) {
      changes.closingSoonNotifiedAt = null;
      // A new closing time restarts the reminders from the stage it is in.
      if (input.closesAt.getTime() !== current.closesAt.getTime()) changes.reminderStage = null;
    }
    const set = Object.fromEntries(Object.entries(changes).filter(([, v]) => v !== undefined));
    if (Object.keys(set).length) await this.db.update(auctions).set(set).where(eq(auctions.id, id));
    if (input.opensAt || input.closesAt) await this.lifecycle.afterLotChanged(id);
    return toAdminAuctionDto(await this.get(id));
  }

  /** Any payment started or captured for this lot, issued or not. */
  private async hasPayments(auctionId: string) {
    const [row] = await this.db
      .select({ id: paymentIntents.id })
      .from(paymentIntents)
      .where(
        and(
          eq(paymentIntents.auctionId, auctionId),
          inArray(paymentIntents.status, ['awaiting_provider', 'verified', 'reconciliation_pending']),
        ),
      )
      .limit(1);
    return Boolean(row);
  }

  async publish(id: string, mode: Exclude<PublishMode, 'draft'>) {
    const current = await this.get(id);
    if (current.status !== 'draft') {
      throw appError(HttpStatus.CONFLICT, 'NOT_A_DRAFT', 'Only drafts can be published.');
    }
    if (mode === 'schedule' && current.closesAt <= new Date()) {
      throw appError(HttpStatus.BAD_REQUEST, 'WINDOW_IN_PAST', 'The closing time has already passed; edit the dates first.');
    }
    const { status, queuePosition } = await this.statusFor(mode, current);
    const superRunMinutes =
      current.superRunMinutes ??
      Math.max(60, Math.round((current.closesAt.getTime() - current.opensAt.getTime()) / 60000));
    await this.db
      .update(auctions)
      .set({ status, queuePosition, superRunMinutes: current.isSuperBid ? superRunMinutes : null })
      .where(eq(auctions.id, id));
    if (status === 'queued') await this.lifecycle.promoteSuperBidQueue();
    await this.lifecycle.afterLotChanged(id);
    return toAdminAuctionDto(await this.get(id));
  }

  async closeNow(id: string) {
    const current = await this.get(id);
    if (current.status !== 'live') {
      throw appError(HttpStatus.CONFLICT, 'NOT_LIVE', 'Only live auctions can be closed.');
    }
    await this.lifecycle.settle(id, true);
    await this.lifecycle.promoteSuperBidQueue();
    return toAdminAuctionDto(await this.get(id));
  }

  /** Cancels the lot and refunds every ticket sold for it. */
  async cancel(id: string, reason: string) {
    const refunded = await this.db.transaction(async (tx) => {
      const [auction] = await tx.select().from(auctions).where(eq(auctions.id, id)).for('update');
      if (!auction) throw new NotFoundException('Auction not found');
      if (auction.status === 'completed' || auction.status === 'cancelled') {
        throw appError(HttpStatus.CONFLICT, 'AUCTION_FINAL', 'This auction is already final.');
      }
      const now = new Date();
      const paid = await tx
        .update(paymentIntents)
        .set({ status: 'refunded', refundedAt: now, failureReason: `Auction cancelled: ${reason}` })
        .where(
          and(
            eq(paymentIntents.auctionId, id),
            inArray(paymentIntents.status, ['verified', 'reconciliation_pending']),
          ),
        )
        .returning({
          id: paymentIntents.id,
          userId: paymentIntents.userId,
          method: paymentIntents.method,
          amountMinor: paymentIntents.amountMinor,
          receiptId: paymentIntents.receiptId,
        });
      for (const payment of paid) {
        await this.wallet.refundOrder(tx, payment, `Refund: ${auction.lotCode} cancelled · ${payment.receiptId}`);
      }
      await tx
        .update(bidEntries)
        .set({ status: 'closed_no_winner', statusUpdatedAt: now })
        .where(eq(bidEntries.auctionId, id));
      await tx
        .update(auctions)
        .set({
          status: 'cancelled',
          isAdminFlash: false,
          queuePosition: null,
          winnerSummaryText: 'Cancelled • All tickets refunded',
        })
        .where(eq(auctions.id, id));
      const userIds = [...new Set(paid.map((p) => p.userId))];
      await this.notifications.notify(
        userIds.map((userId) => ({
          userId,
          type: 'payment_success' as const,
          title: `Refund issued: ${auction.title}`,
          body: `${auction.lotCode} was cancelled (${reason}). Every ${ticketPriceLabel(auction.ticketPriceMinor)} ticket you bought for it has been refunded.`,
          auctionId: id,
        })),
        tx,
      );
      return paid.length;
    });
    await this.lifecycle.promoteSuperBidQueue();
    return { auction: toAdminAuctionDto(await this.get(id)), refundedPayments: refunded };
  }

  async setFlash(id: string, enabled: boolean, minutes: number) {
    const current = await this.get(id);
    if (current.status !== 'live') {
      throw appError(HttpStatus.CONFLICT, 'NOT_LIVE', 'Admin Flash applies to live auctions only.');
    }
    const set = enabled
      ? {
          isAdminFlash: true,
          flashMinutes: minutes,
          preFlashClosesAt: current.isAdminFlash ? current.preFlashClosesAt : current.closesAt,
          closesAt: new Date(Date.now() + minutes * 60000),
          closingSoonNotifiedAt: null,
          reminderStage: null,
        }
      : {
          isAdminFlash: false,
          flashMinutes: null,
          preFlashClosesAt: null,
          closesAt: current.preFlashClosesAt ?? current.closesAt,
          reminderStage: null,
        };
    await this.db.update(auctions).set(set).where(eq(auctions.id, id));
    await this.lifecycle.afterLotChanged(id);
    return toAdminAuctionDto(await this.get(id));
  }

  async remove(id: string) {
    const current = await this.get(id);
    if (current.status !== 'draft' || current.ticketsIssued > 0) {
      throw appError(
        HttpStatus.CONFLICT,
        'NOT_DELETABLE',
        'Only drafts without tickets can be deleted. Cancel the auction instead.',
      );
    }
    await this.db.delete(auctions).where(eq(auctions.id, id));
  }

  async superBidLineup() {
    const rows = await this.db
      .select()
      .from(auctions)
      .where(and(eq(auctions.isSuperBid, true), inArray(auctions.status, ['live', 'queued'])))
      .orderBy(
        sql`case when ${auctions.status} = 'live' then 0 else 1 end`,
        sql`${auctions.queuePosition} asc nulls last`,
        asc(auctions.createdAt),
      );
    return rows.map(toAdminAuctionDto);
  }

  async reorderQueue(ids: string[]) {
    await this.db.transaction(async (tx) => {
      for (const [index, id] of ids.entries()) {
        await tx
          .update(auctions)
          .set({ queuePosition: index + 1 })
          .where(and(eq(auctions.id, id), eq(auctions.status, 'queued')));
      }
    });
    return this.superBidLineup();
  }
}
