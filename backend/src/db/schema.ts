import { sql } from 'drizzle-orm';
import {
  bigint,
  boolean,
  bytea,
  check,
  index,
  integer,
  jsonb,
  numeric,
  pgEnum,
  pgSequence,
  pgTable,
  serial,
  smallint,
  text,
  timestamp,
  uniqueIndex,
} from 'drizzle-orm/pg-core';

const timestamps = {
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true })
    .notNull()
    .defaultNow()
    .$onUpdate(() => new Date()),
};

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

export const kycStatus = pgEnum('kyc_status', ['unverified', 'pending_review', 'verified']);
export const userStatus = pgEnum('user_status', ['active', 'suspended', 'deleted']);
export const adminRole = pgEnum('admin_role', ['super_admin', 'operator', 'support']);
/**
 * `draft`: being prepared, invisible. `queued`: a Super Bid waiting its turn,
 * invisible. `upcoming` -> `live` -> `completed`, or `cancelled` (refunded).
 */
export const auctionStatus = pgEnum('auction_status', [
  'draft',
  'queued',
  'upcoming',
  'live',
  'completed',
  'cancelled',
]);
export const paymentMethod = pgEnum('payment_method', ['telebirr', 'cbe_birr', 'chapa', 'bank_card', 'wallet']);
/** Where a member sent the money for a manual wallet top-up. */
export const depositChannel = pgEnum('deposit_channel', ['telebirr', 'cbe']);
export const depositStatus = pgEnum('deposit_status', ['pending', 'approved', 'rejected']);
export const walletEntryKind = pgEnum('wallet_entry_kind', ['deposit', 'ticket_purchase', 'refund']);
export const paymentStatus = pgEnum('payment_status', [
  'awaiting_provider',
  'verified',
  'failed',
  'reconciliation_pending',
  'refunded',
]);
export const bidStatus = pgEnum('bid_status', [
  'currently_unique',
  'duplicate',
  'won',
  'not_won',
  'closed_no_winner',
]);
export const notificationType = pgEnum('notification_type', [
  'payment_success',
  'bid_accepted',
  'bid_status_changed',
  'auction_closing_soon',
  'results_available',
  'winner_announced',
  'delivery_update',
  'new_auction',
]);
export const supportCategory = pgEnum('support_category', [
  'payment_issue',
  'ticket_or_bid_issue',
  'winner_or_delivery',
  'account_verification',
]);
export const supportStatus = pgEnum('support_status', ['open', 'in_progress', 'resolved', 'closed']);
export const supportAuthor = pgEnum('support_author', ['member', 'support']);
export const winnerStatus = pgEnum('winner_status', ['pending_audit', 'audited', 'delivered', 'collected']);

// Human-readable reference numbers.
export const ticketRefSeq = pgSequence('ticket_ref_seq', { startWith: 90000 });
export const receiptRefSeq = pgSequence('receipt_ref_seq', { startWith: 90000 });
export const supportRefSeq = pgSequence('support_ref_seq', { startWith: 100 });
export const lotRefSeq = pgSequence('lot_ref_seq', { startWith: 100 });

// ---------------------------------------------------------------------------
// People
// ---------------------------------------------------------------------------

export const users = pgTable(
  'users',
  {
    id: text().primaryKey(),
    fullName: text('full_name').notNull(),
    phoneE164: text('phone_e164').notNull().unique(),
    email: text().unique(),
    passwordHash: text('password_hash'),
    city: text().notNull().default('Addis Ababa'),
    phoneVerified: boolean('phone_verified').notNull().default(false),
    kycStatus: kycStatus('kyc_status').notNull().default('unverified'),
    winnerPublicConsent: boolean('winner_public_consent').notNull().default(false),
    notifyBidStatus: boolean('notify_bid_status').notNull().default(true),
    notifyClosingSoon: boolean('notify_closing_soon').notNull().default(true),
    notifyWinners: boolean('notify_winners').notNull().default(true),
    notifyPayments: boolean('notify_payments').notNull().default(true),
    status: userStatus().notNull().default('active'),
    lastSeenAt: timestamp('last_seen_at', { withTimezone: true }),
    /** Geez Wallet balance in santim; moves only together with a wallet_ledger row. */
    walletBalanceMinor: integer('wallet_balance_minor').notNull().default(0),
    /** Linked after a sign-in inside the Telegram Mini App; later opens sign in with it. */
    telegramUserId: bigint('telegram_user_id', { mode: 'number' }).unique('users_telegram_user_id_uq'),
    ...timestamps,
  },
  (t) => [
    index('users_created_idx').on(t.createdAt),
    check('users_wallet_balance_non_negative', sql`${t.walletBalanceMinor} >= 0`),
  ],
);

export const admins = pgTable('admins', {
  id: text().primaryKey(),
  email: text().notNull().unique(),
  fullName: text('full_name').notNull(),
  passwordHash: text('password_hash').notNull(),
  role: adminRole().notNull().default('operator'),
  active: boolean().notNull().default(true),
  lastLoginAt: timestamp('last_login_at', { withTimezone: true }),
  ...timestamps,
});

export const otpChallenges = pgTable(
  'otp_challenges',
  {
    id: serial().primaryKey(),
    phoneE164: text('phone_e164').notNull(),
    codeHash: text('code_hash').notNull(),
    attempts: integer().notNull().default(0),
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
    consumedAt: timestamp('consumed_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('otp_phone_idx').on(t.phoneE164, t.createdAt)],
);

export const passwordResets = pgTable('password_resets', {
  tokenHash: text('token_hash').primaryKey(),
  userId: text('user_id')
    .notNull()
    .references(() => users.id, { onDelete: 'cascade' }),
  expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
  usedAt: timestamp('used_at', { withTimezone: true }),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
});

export const deviceTokens = pgTable('device_tokens', {
  token: text().primaryKey(),
  userId: text('user_id')
    .notNull()
    .references(() => users.id, { onDelete: 'cascade' }),
  platform: text().notNull().default('unknown'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
});

// ---------------------------------------------------------------------------
// Auctions
// ---------------------------------------------------------------------------

export type ProductSpec = { label: string; value: string };

export const auctionCategories = pgTable('auction_categories', {
  slug: text().primaryKey(),
  name: text().notNull().unique(),
  ...timestamps,
});

export const auctions = pgTable(
  'auctions',
  {
    id: text().primaryKey(),
    lotCode: text('lot_code').notNull().unique(),
    title: text().notNull(),
    subtitle: text().notNull().default(''),
    description: text().notNull().default(''),
    category: text()
      .notNull()
      .references(() => auctionCategories.slug),
    status: auctionStatus().notNull().default('draft'),
    retailValueEtb: integer('retail_value_etb').notNull(),
    /** Entry price set by the admin per lot, in santim. Locked once anyone pays. */
    ticketPriceMinor: integer('ticket_price_minor').notNull().default(5000),
    images: jsonb().$type<string[]>().notNull().default([]),
    condition: text().notNull().default(''),
    warrantySummary: text('warranty_summary').notNull().default(''),
    specs: jsonb().$type<ProductSpec[]>().notNull().default([]),
    opensAt: timestamp('opens_at', { withTimezone: true }).notNull(),
    closesAt: timestamp('closes_at', { withTimezone: true }).notNull(),
    isFeatured: boolean('is_featured').notNull().default(false),
    isSuperBid: boolean('is_super_bid').notNull().default(false),
    /** Run length used when a queued Super Bid is promoted to live. */
    superRunMinutes: integer('super_run_minutes'),
    queuePosition: integer('queue_position'),
    isAdminFlash: boolean('is_admin_flash').notNull().default(false),
    flashMinutes: integer('flash_minutes'),
    /** closes_at before an admin flash shortened it, restored when flash ends. */
    preFlashClosesAt: timestamp('pre_flash_closes_at', { withTimezone: true }),
    ticketsIssued: integer('tickets_issued').notNull().default(0),
    participantsCount: integer('participants_count').notNull().default(0),
    winnerSummaryText: text('winner_summary_text'),
    closingSoonNotifiedAt: timestamp('closing_soon_notified_at', { withTimezone: true }),
    /** When members were told about this lot (new-prize notification); null until published. */
    announcedAt: timestamp('announced_at', { withTimezone: true }),
    /** Last closing reminder sent, as an index into REMINDER_STAGES (lifecycle/reminders.ts); null = none. */
    reminderStage: smallint('reminder_stage'),
    settledAt: timestamp('settled_at', { withTimezone: true }),
    ...timestamps,
  },
  (t) => [
    index('auctions_status_closes_idx').on(t.status, t.closesAt),
    index('auctions_queue_idx').on(t.status, t.queuePosition),
    check('auctions_ticket_price_positive', sql`${t.ticketPriceMinor} > 0`),
    check('auctions_window_valid', sql`${t.closesAt} > ${t.opensAt}`),
  ],
);

// ---------------------------------------------------------------------------
// Payments, tickets, bids
// ---------------------------------------------------------------------------

export const paymentIntents = pgTable(
  'payment_intents',
  {
    id: text().primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    auctionId: text('auction_id')
      .notNull()
      .references(() => auctions.id),
    idempotencyKey: text('idempotency_key').notNull(),
    method: paymentMethod().notNull(),
    amountMinor: integer('amount_minor').notNull(),
    bidAmount: numeric('bid_amount', { precision: 4, scale: 2 }).notNull(),
    status: paymentStatus().notNull().default('awaiting_provider'),
    receiptId: text('receipt_id').notNull().unique(),
    /** Hosted-checkout provider ('chapa', 'meskelpay'); null for sandbox payments. */
    provider: text(),
    /** Provider page the member pays on, kept so an unfinished checkout can be resumed. */
    checkoutUrl: text('checkout_url'),
    providerReference: text('provider_reference'),
    failureReason: text('failure_reason'),
    verifiedAt: timestamp('verified_at', { withTimezone: true }),
    refundedAt: timestamp('refunded_at', { withTimezone: true }),
    ...timestamps,
  },
  (t) => [
    uniqueIndex('payment_intents_user_idem_uq').on(t.userId, t.idempotencyKey),
    index('payment_intents_status_idx').on(t.status, t.createdAt),
    index('payment_intents_user_idx').on(t.userId, t.createdAt),
  ],
);

export const paymentIntentBids = pgTable(
  'payment_intent_bids',
  {
    paymentIntentId: text('payment_intent_id')
      .notNull()
      .references(() => paymentIntents.id, { onDelete: 'cascade' }),
    position: integer().notNull(),
    bidAmount: numeric('bid_amount', { precision: 4, scale: 2 }).notNull(),
  },
  (t) => [
    uniqueIndex('payment_intent_bids_position_uq').on(t.paymentIntentId, t.position),
    uniqueIndex('payment_intent_bids_amount_uq').on(t.paymentIntentId, t.bidAmount),
  ],
);

export const tickets = pgTable(
  'tickets',
  {
    id: text().primaryKey(),
    reference: text().notNull().unique(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    auctionId: text('auction_id')
      .notNull()
      .references(() => auctions.id),
    paymentIntentId: text('payment_intent_id')
      .notNull()
      .references(() => paymentIntents.id),
    issuedAt: timestamp('issued_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('tickets_auction_idx').on(t.auctionId),
    index('tickets_payment_intent_idx').on(t.paymentIntentId),
  ],
);

export const bidEntries = pgTable(
  'bid_entries',
  {
    id: text().primaryKey(),
    /** 1:1 with the ticket that paid for it. */
    ticketId: text('ticket_id')
      .notNull()
      .unique()
      .references(() => tickets.id),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    auctionId: text('auction_id')
      .notNull()
      .references(() => auctions.id),
    amount: numeric('amount', { precision: 4, scale: 2 }).notNull(),
    status: bidStatus().notNull(),
    wasPreviouslyUnique: boolean('was_previously_unique').notNull().default(false),
    statusUpdatedAt: timestamp('status_updated_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('bid_entries_auction_amount_idx').on(t.auctionId, t.amount),
    index('bid_entries_user_idx').on(t.userId, t.createdAt),
    check('bid_entries_amount_range', sql`${t.amount} >= 0.01 AND ${t.amount} <= 99.99`),
  ],
);

// ---------------------------------------------------------------------------
// Geez Wallet: manual top-ups approved by an admin, spent on tickets
// ---------------------------------------------------------------------------

export const walletDeposits = pgTable(
  'wallet_deposits',
  {
    id: text().primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    channel: depositChannel().notNull(),
    /** What the member says they sent. */
    amountMinor: integer('amount_minor').notNull(),
    /** What the admin credited after checking the transfer. */
    approvedAmountMinor: integer('approved_amount_minor'),
    transactionId: text('transaction_id'),
    screenshot: bytea(),
    screenshotMime: text('screenshot_mime'),
    status: depositStatus().notNull().default('pending'),
    rejectionReason: text('rejection_reason'),
    reviewedBy: text('reviewed_by').references(() => admins.id),
    reviewedAt: timestamp('reviewed_at', { withTimezone: true }),
    ...timestamps,
  },
  (t) => [
    index('wallet_deposits_status_idx').on(t.status, t.createdAt),
    index('wallet_deposits_user_idx').on(t.userId, t.createdAt),
    // One transfer can't be claimed twice (a rejected claim frees it).
    uniqueIndex('wallet_deposits_txn_uq')
      .on(t.channel, sql`lower(${t.transactionId})`)
      .where(sql`${t.transactionId} is not null and ${t.status} <> 'rejected'`),
    check('wallet_deposits_amount_positive', sql`${t.amountMinor} > 0`),
    check('wallet_deposits_has_proof', sql`${t.transactionId} is not null or ${t.screenshot} is not null`),
  ],
);

export const walletLedger = pgTable(
  'wallet_ledger',
  {
    id: text().primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    kind: walletEntryKind().notNull(),
    /** Positive for money in, negative for money out. */
    deltaMinor: integer('delta_minor').notNull(),
    balanceAfterMinor: integer('balance_after_minor').notNull(),
    depositId: text('deposit_id').references(() => walletDeposits.id),
    paymentIntentId: text('payment_intent_id').references(() => paymentIntents.id),
    note: text().notNull().default(''),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('wallet_ledger_user_idx').on(t.userId, t.createdAt),
    // Each deposit is credited once; each order is charged once and refunded once.
    uniqueIndex('wallet_ledger_deposit_uq').on(t.depositId).where(sql`${t.depositId} is not null`),
    uniqueIndex('wallet_ledger_intent_kind_uq')
      .on(t.paymentIntentId, t.kind)
      .where(sql`${t.paymentIntentId} is not null`),
  ],
);

// ---------------------------------------------------------------------------
// Results, messaging, support
// ---------------------------------------------------------------------------

export const winners = pgTable('winners', {
  id: text().primaryKey(),
  auctionId: text('auction_id')
    .notNull()
    .unique()
    .references(() => auctions.id),
  bidEntryId: text('bid_entry_id').references(() => bidEntries.id),
  userId: text('user_id').references(() => users.id),
  winningAmount: numeric('winning_amount', { precision: 4, scale: 2 }).notNull(),
  status: winnerStatus().notNull().default('pending_audit'),
  published: boolean().notNull().default(false),
  winnerDisplayLabel: text('winner_display_label').notNull(),
  winnerCity: text('winner_city').notNull().default(''),
  publicConsent: boolean('public_consent').notNull().default(false),
  totalVerifiedEntries: integer('total_verified_entries').notNull().default(0),
  closedAt: timestamp('closed_at', { withTimezone: true }).notNull(),
  ...timestamps,
});

export const notifications = pgTable(
  'notifications',
  {
    id: text().primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    type: notificationType().notNull(),
    title: text().notNull(),
    body: text().notNull(),
    isRead: boolean('is_read').notNull().default(false),
    auctionId: text('auction_id'),
    ticketReference: text('ticket_reference'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    /** Set when the push dispatcher claims the row; null = push still pending. */
    pushedAt: timestamp('pushed_at', { withTimezone: true }),
  },
  (t) => [
    index('notifications_user_idx').on(t.userId, t.createdAt),
    index('notifications_push_pending_idx').on(t.createdAt).where(sql`${t.pushedAt} is null`),
  ],
);

export const supportTickets = pgTable(
  'support_tickets',
  {
    id: text().primaryKey(),
    code: text().notNull().unique(),
    userId: text('user_id')
      .notNull()
      .references(() => users.id),
    category: supportCategory().notNull(),
    subject: text().notNull(),
    description: text().notNull(),
    referenceCode: text('reference_code'),
    status: supportStatus().notNull().default('open'),
    adminResponse: text('admin_response'),
    respondedAt: timestamp('responded_at', { withTimezone: true }),
    ...timestamps,
  },
  (t) => [
    index('support_tickets_user_idx').on(t.userId, t.createdAt),
    index('support_tickets_status_idx').on(t.status, t.createdAt),
  ],
);

/** One message in a support conversation: a member follow-up or a support reply. */
export const supportMessages = pgTable(
  'support_messages',
  {
    id: text().primaryKey(),
    ticketId: text('ticket_id')
      .notNull()
      .references(() => supportTickets.id, { onDelete: 'cascade' }),
    author: supportAuthor().notNull(),
    adminId: text('admin_id').references(() => admins.id),
    body: text().notNull(),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('support_messages_ticket_idx').on(t.ticketId, t.createdAt)],
);

export const faqs = pgTable('faqs', {
  id: text().primaryKey(),
  question: text().notNull(),
  answer: text().notNull(),
  category: text().notNull(),
  sortOrder: integer('sort_order').notNull().default(0),
  published: boolean().notNull().default(true),
  ...timestamps,
});

export const auditLogs = pgTable(
  'audit_logs',
  {
    id: serial().primaryKey(),
    adminId: text('admin_id').references(() => admins.id),
    action: text().notNull(),
    entityType: text('entity_type').notNull(),
    entityId: text('entity_id'),
    details: jsonb().$type<Record<string, unknown>>().notNull().default({}),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('audit_logs_created_idx').on(t.createdAt)],
);

export type UserRow = typeof users.$inferSelect;
export type AdminRow = typeof admins.$inferSelect;
export type AuctionRow = typeof auctions.$inferSelect;
export type PaymentIntentRow = typeof paymentIntents.$inferSelect;
export type BidEntryRow = typeof bidEntries.$inferSelect;
export type NotificationRow = typeof notifications.$inferSelect;
export type SupportTicketRow = typeof supportTickets.$inferSelect;
export type SupportMessageRow = typeof supportMessages.$inferSelect;
export type WinnerRow = typeof winners.$inferSelect;
export type FaqRow = typeof faqs.$inferSelect;
export type WalletDepositRow = typeof walletDeposits.$inferSelect;
export type WalletLedgerRow = typeof walletLedger.$inferSelect;
