import { HttpStatus, Injectable, NotFoundException } from '@nestjs/common';
import { PasswordHasher } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, asc, count, desc, eq, gte, ilike, inArray, or, sql, type SQL } from 'drizzle-orm';
import { toAdminDto, toFaqDto, toSupportTicketDto } from '../common/dto.js';
import { appError, isUniqueViolation } from '../common/errors.js';
import { newId } from '../common/ids.js';
import { canonicalAmount } from '../common/money.js';
import { pageOffset, type Page } from '../common/pagination.js';
import type { Database } from '../db/database.js';
import {
  admins,
  auctions,
  bidEntries,
  faqs,
  paymentIntents,
  supportMessages,
  supportTickets,
  tickets,
  users,
  winners,
  type AdminRow,
  type BidEntryRow,
  type PaymentIntentRow,
  type SupportTicketRow,
  type UserRow,
  type WinnerRow,
} from '../db/schema.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { messagesByTicket, ticketsWithMessages } from '../support/support-messages.js';

type PageQ = { page: number; pageSize: number; q?: string };

function definedOnly<T extends object>(input: T): Partial<T> {
  return Object.fromEntries(Object.entries(input).filter(([, v]) => v !== undefined)) as Partial<T>;
}

/** Admin reads and actions for users, payments, bids, winners, support, FAQs and admins. */
@Injectable()
export class AdminOpsService {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly hasher: PasswordHasher,
    private readonly notifications: NotificationsService,
  ) {}

  // ---------------------------------------------------------------- dashboard

  async dashboard() {
    const startOfDay = new Date();
    startOfDay.setHours(0, 0, 0, 0);
    const verified = eq(paymentIntents.status, 'verified');
    const sumMinor = sql<number>`coalesce(sum(${paymentIntents.amountMinor}), 0)::int`;
    const [
      [activeUsers],
      [newUsersToday],
      [liveAuctions],
      [queuedSuper],
      [revenueAll],
      [revenueToday],
      [ticketsToday],
      [reconciliation],
      [openSupport],
      [pendingAudit],
      revenueByDay,
      recentPayments,
      closingSoon,
    ] = await Promise.all([
      this.db.select({ n: count() }).from(users).where(eq(users.status, 'active')),
      this.db.select({ n: count() }).from(users).where(gte(users.createdAt, startOfDay)),
      this.db.select({ n: count() }).from(auctions).where(eq(auctions.status, 'live')),
      this.db.select({ n: count() }).from(auctions).where(eq(auctions.status, 'queued')),
      this.db.select({ minor: sumMinor }).from(paymentIntents).where(verified),
      this.db
        .select({ minor: sumMinor })
        .from(paymentIntents)
        .where(and(verified, gte(paymentIntents.verifiedAt, startOfDay))),
      this.db.select({ n: count() }).from(tickets).where(gte(tickets.issuedAt, startOfDay)),
      this.db
        .select({ n: count() })
        .from(paymentIntents)
        .where(eq(paymentIntents.status, 'reconciliation_pending')),
      this.db
        .select({ n: count() })
        .from(supportTickets)
        .where(inArray(supportTickets.status, ['open', 'in_progress'])),
      this.db.select({ n: count() }).from(winners).where(eq(winners.status, 'pending_audit')),
      this.db.execute<{ day: string; revenue_etb: number; tickets: number }>(sql`
        select to_char(d.day, 'YYYY-MM-DD') as day,
               (coalesce(sum(p.amount_minor), 0) / 100)::int as revenue_etb,
               coalesce((
                 select count(t.id)::int
                 from payment_intents paid
                 inner join tickets t on t.payment_intent_id = paid.id
                 where paid.status = 'verified'
                   and paid.verified_at >= d.day
                   and paid.verified_at < d.day + interval '1 day'
               ), 0)::int as tickets
        from generate_series(current_date - interval '13 days', current_date, interval '1 day') as d(day)
        left join payment_intents p
          on p.status = 'verified' and p.verified_at >= d.day and p.verified_at < d.day + interval '1 day'
        group by d.day
        order by d.day`),
      this.db
        .select({
          id: paymentIntents.id,
          receiptId: paymentIntents.receiptId,
          status: paymentIntents.status,
          method: paymentIntents.method,
          createdAt: paymentIntents.createdAt,
          userName: users.fullName,
          auctionTitle: auctions.title,
        })
        .from(paymentIntents)
        .innerJoin(users, eq(users.id, paymentIntents.userId))
        .innerJoin(auctions, eq(auctions.id, paymentIntents.auctionId))
        .orderBy(desc(paymentIntents.createdAt))
        .limit(8),
      this.db
        .select({
          id: auctions.id,
          lotCode: auctions.lotCode,
          title: auctions.title,
          closesAt: auctions.closesAt,
          ticketsIssued: auctions.ticketsIssued,
          isSuperBid: auctions.isSuperBid,
          isAdminFlash: auctions.isAdminFlash,
        })
        .from(auctions)
        .where(eq(auctions.status, 'live'))
        .orderBy(asc(auctions.closesAt))
        .limit(6),
    ]);
    return {
      kpis: {
        activeUsers: activeUsers.n,
        newUsersToday: newUsersToday.n,
        liveAuctions: liveAuctions.n,
        queuedSuperBids: queuedSuper.n,
        revenueTotalEtb: revenueAll.minor / 100,
        revenueTodayEtb: revenueToday.minor / 100,
        ticketsToday: ticketsToday.n,
        pendingReconciliation: reconciliation.n,
        openSupportTickets: openSupport.n,
        winnersPendingAudit: pendingAudit.n,
      },
      revenueByDay: revenueByDay.rows.map((r) => ({
        day: r.day,
        revenueEtb: Number(r.revenue_etb),
        tickets: Number(r.tickets),
      })),
      recentPayments,
      closingSoon,
    };
  }

  async profitability() {
    const result = await this.db.execute<{
      id: string;
      lot_code: string;
      title: string;
      category: string;
      status: string;
      retail_value_etb: number;
      verified_revenue_minor: number | string;
      refunded_minor: number | string;
      verified_payments: number;
      refunded_payments: number;
    }>(sql`
      select a.id, a.lot_code, a.title, a.category, a.status, a.retail_value_etb,
             coalesce(sum(case when p.status = 'verified' then p.amount_minor else 0 end), 0)::bigint as verified_revenue_minor,
             coalesce(sum(case when p.status = 'refunded' then p.amount_minor else 0 end), 0)::bigint as refunded_minor,
             count(p.id) filter (where p.status = 'verified')::int as verified_payments,
             count(p.id) filter (where p.status = 'refunded')::int as refunded_payments
      from auctions a
      inner join payment_intents p
        on p.auction_id = a.id and p.status in ('verified', 'refunded')
      where a.status <> 'cancelled'
      group by a.id
    `);

    return result.rows
      .map((row) => {
        const verifiedRevenueEtb = Number(row.verified_revenue_minor) / 100;
        return {
          id: row.id,
          lotCode: row.lot_code,
          title: row.title,
          category: row.category,
          status: row.status,
          retailValueEtb: row.retail_value_etb,
          verifiedRevenueEtb,
          refundedEtb: Number(row.refunded_minor) / 100,
          verifiedPayments: row.verified_payments,
          refundedPayments: row.refunded_payments,
          estimatedProfitEtb: verifiedRevenueEtb > 0 ? verifiedRevenueEtb - row.retail_value_etb : null,
        };
      })
      .sort((a, b) => (b.estimatedProfitEtb ?? Number.NEGATIVE_INFINITY) - (a.estimatedProfitEtb ?? Number.NEGATIVE_INFINITY));
  }

  // -------------------------------------------------------------------- users

  async users(q: PageQ & { status?: UserRow['status'] }): Promise<Page<unknown>> {
    const filters: SQL[] = [];
    if (q.status) filters.push(eq(users.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(or(ilike(users.fullName, like), ilike(users.phoneE164, like), ilike(users.email, like))!);
    }
    const where = filters.length ? and(...filters) : undefined;
    const [items, [{ total }]] = await Promise.all([
      this.db
        .select({
          id: users.id,
          fullName: users.fullName,
          phoneE164: users.phoneE164,
          email: users.email,
          city: users.city,
          status: users.status,
          kycStatus: users.kycStatus,
          createdAt: users.createdAt,
          bids: sql<number>`(select count(*)::int from bid_entries b where b.user_id = "users"."id")`,
          spentEtb: sql<number>`(select (coalesce(sum(p.amount_minor), 0) / 100)::int from payment_intents p where p.user_id = "users"."id" and p.status = 'verified')`,
        })
        .from(users)
        .where(where)
        .orderBy(desc(users.createdAt))
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db.select({ total: count() }).from(users).where(where),
    ]);
    return { items, total, page: q.page, pageSize: q.pageSize };
  }

  async userDetail(id: string) {
    const [row] = await this.db.select().from(users).where(eq(users.id, id)).limit(1);
    if (!row) throw new NotFoundException('User not found');
    const { passwordHash, ...user } = row;
    const [bids, payments, support] = await Promise.all([
      this.db
        .select({
          id: bidEntries.id,
          amount: bidEntries.amount,
          status: bidEntries.status,
          createdAt: bidEntries.createdAt,
          ticketReference: tickets.reference,
          auctionId: auctions.id,
          auctionTitle: auctions.title,
        })
        .from(bidEntries)
        .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
        .innerJoin(auctions, eq(auctions.id, bidEntries.auctionId))
        .where(eq(bidEntries.userId, id))
        .orderBy(desc(bidEntries.createdAt))
        .limit(100),
      this.db
        .select({ p: paymentIntents, auctionTitle: auctions.title })
        .from(paymentIntents)
        .innerJoin(auctions, eq(auctions.id, paymentIntents.auctionId))
        .where(eq(paymentIntents.userId, id))
        .orderBy(desc(paymentIntents.createdAt))
        .limit(100),
      this.db
        .select()
        .from(supportTickets)
        .where(eq(supportTickets.userId, id))
        .orderBy(desc(supportTickets.createdAt)),
    ]);
    return {
      user: { ...user, hasPassword: Boolean(passwordHash) },
      bids: bids.map((b) => ({ ...b, amount: canonicalAmount(b.amount), status: b.status.toUpperCase() })),
      payments: payments.map((r) => ({
        ...r.p,
        auctionTitle: r.auctionTitle,
        bidAmount: canonicalAmount(r.p.bidAmount),
      })),
      supportTickets: await ticketsWithMessages(this.db, support),
    };
  }

  async updateUser(id: string, input: { status?: 'active' | 'suspended'; kycStatus?: UserRow['kycStatus'] }) {
    const [current] = await this.db.select({ status: users.status }).from(users).where(eq(users.id, id)).limit(1);
    if (!current) throw new NotFoundException('User not found');
    if (current.status === 'deleted') {
      throw appError(HttpStatus.CONFLICT, 'USER_DELETED', 'Deleted accounts cannot be changed.');
    }
    const set = definedOnly(input);
    if (Object.keys(set).length) await this.db.update(users).set(set).where(eq(users.id, id));
    return this.userDetail(id);
  }

  // ----------------------------------------------------------------- payments

  async payments(q: PageQ & { status?: PaymentIntentRow['status'] }): Promise<Page<unknown>> {
    const filters: SQL[] = [];
    if (q.status) filters.push(eq(paymentIntents.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(
        or(
          ilike(paymentIntents.receiptId, like),
          ilike(paymentIntents.providerReference, like),
          ilike(users.phoneE164, like),
          ilike(users.fullName, like),
        )!,
      );
    }
    const where = filters.length ? and(...filters) : undefined;
    const [items, [{ total }]] = await Promise.all([
      this.db
        .select({
          id: paymentIntents.id,
          receiptId: paymentIntents.receiptId,
          providerReference: paymentIntents.providerReference,
          method: paymentIntents.method,
          status: paymentIntents.status,
          amountMinor: paymentIntents.amountMinor,
          bidAmount: paymentIntents.bidAmount,
          failureReason: paymentIntents.failureReason,
          createdAt: paymentIntents.createdAt,
          verifiedAt: paymentIntents.verifiedAt,
          refundedAt: paymentIntents.refundedAt,
          userId: users.id,
          userName: users.fullName,
          userPhone: users.phoneE164,
          auctionId: auctions.id,
          auctionTitle: auctions.title,
          ticketReference: sql<string | null>`(
            select t.reference from tickets t
            where t.payment_intent_id = ${paymentIntents.id}
            order by t.issued_at
            limit 1
          )`,
          ticketCount: sql<number>`(
            select count(*)::int from tickets t
            where t.payment_intent_id = ${paymentIntents.id}
          )`,
          bidAmounts: sql<string[]>`coalesce(
            (select array_agg(b.bid_amount::text order by b.position)
             from payment_intent_bids b
             where b.payment_intent_id = ${paymentIntents.id}),
            array[${paymentIntents.bidAmount}::text]
          )`,
        })
        .from(paymentIntents)
        .innerJoin(users, eq(users.id, paymentIntents.userId))
        .innerJoin(auctions, eq(auctions.id, paymentIntents.auctionId))
        .where(where)
        .orderBy(desc(paymentIntents.createdAt))
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db
        .select({ total: count() })
        .from(paymentIntents)
        .innerJoin(users, eq(users.id, paymentIntents.userId))
        .where(where),
    ]);
    return {
      items: items.map(({ amountMinor, ...p }) => ({
        ...p,
        amountEtb: amountMinor / 100,
        bidAmount: canonicalAmount(p.bidAmount),
        bidAmounts: p.bidAmounts.map((amount) => canonicalAmount(amount)),
      })),
      total,
      page: q.page,
      pageSize: q.pageSize,
    };
  }

  // --------------------------------------------------------------------- bids

  async bids(
    q: PageQ & { auctionId?: string; status?: BidEntryRow['status']; sort?: 'amountAsc' | 'amountDesc' },
  ): Promise<Page<unknown>> {
    const filters: SQL[] = [];
    if (q.auctionId) filters.push(eq(bidEntries.auctionId, q.auctionId));
    if (q.status) filters.push(eq(bidEntries.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(
        or(ilike(tickets.reference, like), ilike(users.fullName, like), ilike(users.phoneE164, like))!,
      );
    }
    const where = filters.length ? and(...filters) : undefined;
    const [items, [{ total }]] = await Promise.all([
      this.db
        .select({
          id: bidEntries.id,
          amount: bidEntries.amount,
          timesPicked: sql<number>`(
            select count(*)::int
            from bid_entries matching_bids
            where matching_bids.auction_id = ${bidEntries.auctionId}
              and matching_bids.amount = ${bidEntries.amount}
          )`,
          status: bidEntries.status,
          wasPreviouslyUnique: bidEntries.wasPreviouslyUnique,
          createdAt: bidEntries.createdAt,
          ticketReference: tickets.reference,
          userId: users.id,
          userName: users.fullName,
          userPhone: users.phoneE164,
          auctionId: auctions.id,
          auctionTitle: auctions.title,
          lotCode: auctions.lotCode,
        })
        .from(bidEntries)
        .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
        .innerJoin(users, eq(users.id, bidEntries.userId))
        .innerJoin(auctions, eq(auctions.id, bidEntries.auctionId))
        .where(where)
        .orderBy(
          q.sort === 'amountDesc'
            ? desc(bidEntries.amount)
            : asc(bidEntries.amount),
          q.sort === 'amountDesc'
            ? desc(sql`substring(${tickets.reference} from '[0-9]+$')::bigint`)
            : asc(sql`substring(${tickets.reference} from '[0-9]+$')::bigint`),
        )
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db
        .select({ total: count() })
        .from(bidEntries)
        .innerJoin(tickets, eq(tickets.id, bidEntries.ticketId))
        .innerJoin(users, eq(users.id, bidEntries.userId))
        .where(where),
    ]);
    return {
      items: items.map((b) => ({ ...b, amount: canonicalAmount(b.amount), status: b.status.toUpperCase() })),
      total,
      page: q.page,
      pageSize: q.pageSize,
    };
  }

  // ------------------------------------------------------------------ winners

  async winners() {
    const rows = await this.db
      .select({ w: winners, a: auctions, userName: users.fullName, userPhone: users.phoneE164 })
      .from(winners)
      .innerJoin(auctions, eq(auctions.id, winners.auctionId))
      .leftJoin(users, eq(users.id, winners.userId))
      .orderBy(desc(winners.closedAt));
    return rows.map((r) => ({
      ...r.w,
      winningAmount: canonicalAmount(r.w.winningAmount),
      lotCode: r.a.lotCode,
      auctionTitle: r.a.title,
      image: r.a.images[0] ?? '',
      retailValueEtb: r.a.retailValueEtb,
      userName: r.userName,
      userPhone: r.userPhone,
    }));
  }

  async updateWinner(
    id: string,
    input: { status?: WinnerRow['status']; published?: boolean; winnerDisplayLabel?: string; winnerCity?: string },
  ) {
    const [current] = await this.db.select().from(winners).where(eq(winners.id, id)).limit(1);
    if (!current) throw new NotFoundException('Winner not found');
    const nextStatus = input.status ?? current.status;
    if ((input.published ?? current.published) && nextStatus === 'pending_audit') {
      throw appError(HttpStatus.CONFLICT, 'AUDIT_REQUIRED', 'Audit the result before publishing it.');
    }
    const set = definedOnly(input);
    const [updated] = await this.db.update(winners).set(set).where(eq(winners.id, id)).returning();
    const amount = canonicalAmount(updated.winningAmount);
    if (input.status && input.status !== current.status) {
      const verifiedLabel = input.status === 'pending_audit' ? 'Audit pending' : 'Winner Verified';
      const [auction] = await this.db
        .update(auctions)
        .set({ winnerSummaryText: `Settled at ${amount} ETB • ${verifiedLabel}` })
        .where(eq(auctions.id, updated.auctionId))
        .returning();
      if (updated.userId && input.status !== 'pending_audit') {
        const messages: Record<Exclude<WinnerRow['status'], 'pending_audit'>, string> = {
          audited: `Your winning bid on ${auction.lotCode} passed the official audit. We will contact you about prize delivery.`,
          delivered: `Your prize for ${auction.lotCode} (${auction.title}) has been delivered. Congratulations!`,
          collected: `Your prize for ${auction.lotCode} (${auction.title}) has been collected. Congratulations!`,
        };
        await this.notifications.notify([
          {
            userId: updated.userId,
            type: input.status === 'audited' ? 'winner_announced' : 'delivery_update',
            title: input.status === 'audited' ? `Official winner: ${auction.title}` : `Prize update: ${auction.title}`,
            body: messages[input.status],
            auctionId: auction.id,
          },
        ]);
      }
    }
    return { ...updated, winningAmount: amount };
  }

  // ------------------------------------------------------------------ support

  async supportTickets(q: PageQ & { status?: SupportTicketRow['status'] }): Promise<Page<unknown>> {
    const filters: SQL[] = [];
    if (q.status) filters.push(eq(supportTickets.status, q.status));
    if (q.q) {
      const like = `%${q.q}%`;
      filters.push(
        or(ilike(supportTickets.code, like), ilike(supportTickets.subject, like), ilike(users.fullName, like))!,
      );
    }
    const where = filters.length ? and(...filters) : undefined;
    const [items, [{ total }]] = await Promise.all([
      this.db
        .select({ t: supportTickets, userName: users.fullName, userPhone: users.phoneE164, userId: users.id })
        .from(supportTickets)
        .innerJoin(users, eq(users.id, supportTickets.userId))
        .where(where)
        .orderBy(desc(supportTickets.createdAt))
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db
        .select({ total: count() })
        .from(supportTickets)
        .innerJoin(users, eq(users.id, supportTickets.userId))
        .where(where),
    ]);
    const messages = await messagesByTicket(
      this.db,
      items.map((r) => r.t.id),
    );
    return {
      items: items.map((r) => ({
        ...toSupportTicketDto(r.t, messages.get(r.t.id)),
        userId: r.userId,
        userName: r.userName,
        userPhone: r.userPhone,
      })),
      total,
      page: q.page,
      pageSize: q.pageSize,
    };
  }

  /** A reply is added to the conversation (and kept as the latest reply for older apps). */
  async updateSupportTicket(
    code: string,
    input: { status?: SupportTicketRow['status']; adminResponse?: string },
    adminId: string,
  ) {
    const reply = input.adminResponse?.trim() ?? '';
    const replied = reply !== '';
    const { current, updated } = await this.db.transaction(async (tx) => {
      const [current] = await tx.select().from(supportTickets).where(eq(supportTickets.code, code)).for('update');
      if (!current) throw new NotFoundException('Support ticket not found');
      const status = input.status ?? (replied && current.status === 'open' ? 'in_progress' : current.status);
      const now = new Date();
      if (replied) {
        await tx.insert(supportMessages).values({ id: newId('msg'), ticketId: current.id, author: 'support', adminId, body: reply, createdAt: now });
      }
      const [updated] = await tx
        .update(supportTickets)
        .set({ status, ...(replied ? { adminResponse: reply, respondedAt: now } : {}) })
        .where(eq(supportTickets.id, current.id))
        .returning();
      return { current, updated };
    });
    if (replied || updated.status !== current.status) {
      await this.notifications.notify([
        {
          userId: current.userId,
          type: 'delivery_update',
          title: `Support update: ${current.code}`,
          body: replied
            ? reply.slice(0, 280)
            : `Your request "${current.subject}" is now ${updated.status.replace('_', ' ')}.`,
        },
      ]);
    }
    const messages = await messagesByTicket(this.db, [updated.id]);
    return toSupportTicketDto(updated, messages.get(updated.id));
  }

  // --------------------------------------------------------------------- faqs

  async faqs() {
    const rows = await this.db.select().from(faqs).orderBy(asc(faqs.sortOrder));
    return rows.map((f) => ({ ...toFaqDto(f), sortOrder: f.sortOrder, published: f.published }));
  }

  async createFaq(input: { question: string; answer: string; category: string; sortOrder?: number; published?: boolean }) {
    const [row] = await this.db.insert(faqs).values({ id: newId('faq'), ...input }).returning();
    return row;
  }

  async updateFaq(
    id: string,
    input: Partial<{ question: string; answer: string; category: string; sortOrder: number; published: boolean }>,
  ) {
    const set = definedOnly(input);
    const [row] = Object.keys(set).length
      ? await this.db.update(faqs).set(set).where(eq(faqs.id, id)).returning()
      : await this.db.select().from(faqs).where(eq(faqs.id, id));
    if (!row) throw new NotFoundException('FAQ not found');
    return row;
  }

  async deleteFaq(id: string) {
    const deleted = await this.db.delete(faqs).where(eq(faqs.id, id)).returning({ id: faqs.id });
    if (!deleted.length) throw new NotFoundException('FAQ not found');
  }

  // ------------------------------------------------------------------- admins

  async admins() {
    const rows = await this.db.select().from(admins).orderBy(asc(admins.createdAt));
    return rows.map(({ passwordHash: _omit, ...a }) => toAdminDto(a));
  }

  async createAdmin(input: { email: string; fullName: string; role: AdminRow['role']; password: string }) {
    try {
      const [row] = await this.db
        .insert(admins)
        .values({
          id: newId('adm'),
          email: input.email,
          fullName: input.fullName,
          role: input.role,
          passwordHash: await this.hasher.hash(input.password),
        })
        .returning();
      const { passwordHash: _omit, ...safe } = row;
      return toAdminDto(safe);
    } catch (error) {
      if (isUniqueViolation(error)) {
        throw appError(HttpStatus.CONFLICT, 'ADMIN_EXISTS', 'An admin with this email already exists.');
      }
      throw error;
    }
  }

  async updateAdmin(
    actorId: string,
    id: string,
    input: { role?: AdminRow['role']; active?: boolean; password?: string; fullName?: string },
  ) {
    if (actorId === id && (input.active === false || (input.role && input.role !== 'super_admin'))) {
      throw appError(HttpStatus.CONFLICT, 'SELF_LOCKOUT', 'You cannot deactivate or demote your own account.');
    }
    const set: Partial<typeof admins.$inferInsert> = definedOnly({
      role: input.role,
      active: input.active,
      fullName: input.fullName,
    });
    if (input.password) set.passwordHash = await this.hasher.hash(input.password);
    const [row] = Object.keys(set).length
      ? await this.db.update(admins).set(set).where(eq(admins.id, id)).returning()
      : await this.db.select().from(admins).where(eq(admins.id, id));
    if (!row) throw new NotFoundException('Admin not found');
    const { passwordHash: _omit, ...safe } = row;
    return toAdminDto(safe);
  }

  /** Customers who bid on one auction (for targeted notifications). */
  async auctionParticipantIds(auctionId: string) {
    const rows = await this.db
      .selectDistinct({ userId: bidEntries.userId })
      .from(bidEntries)
      .where(eq(bidEntries.auctionId, auctionId));
    return rows.map((r) => r.userId);
  }
}
