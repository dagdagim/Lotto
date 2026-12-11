import { z } from 'zod';
import { DEFAULT_TICKET_PRICE_ETB, MAX_TICKET_PRICE_ETB } from '../common/money.js';

const category = z.string().trim().min(2).max(60);
const spec = z.object({ label: z.string().trim().min(1).max(40), value: z.string().trim().min(1).max(120) });

export const auctionFields = {
  title: z.string().trim().min(3).max(120),
  subtitle: z.string().trim().max(160),
  description: z.string().trim().max(4000),
  category,
  retailValueEtb: z.number().int().positive().max(1_000_000_000),
  ticketPriceEtb: z.number().int().min(1).max(MAX_TICKET_PRICE_ETB),
  images: z.array(z.string().trim().min(1).max(500)).min(1).max(8),
  condition: z.string().trim().max(120),
  warrantySummary: z.string().trim().max(200),
  specs: z.array(spec).max(16),
  opensAt: z.coerce.date(),
  closesAt: z.coerce.date(),
  isFeatured: z.boolean(),
  isSuperBid: z.boolean(),
  superRunMinutes: z.number().int().min(15).max(60 * 24 * 60).optional(),
};

export const createAuctionSchema = z.object({
  ...auctionFields,
  subtitle: auctionFields.subtitle.default(''),
  description: auctionFields.description.default(''),
  ticketPriceEtb: auctionFields.ticketPriceEtb.default(DEFAULT_TICKET_PRICE_ETB),
  condition: auctionFields.condition.default(''),
  warrantySummary: auctionFields.warrantySummary.default(''),
  specs: auctionFields.specs.default([]),
  isFeatured: auctionFields.isFeatured.default(false),
  isSuperBid: auctionFields.isSuperBid.default(false),
  mode: z.enum(['draft', 'schedule', 'queue']).default('draft'),
});
export type CreateAuction = z.infer<typeof createAuctionSchema>;

export const createAuctionCategorySchema = z.object({
  name: z.string().trim().min(2).max(60),
});

export const updateAuctionSchema = z.object(auctionFields).partial();
export type UpdateAuction = z.infer<typeof updateAuctionSchema>;

export const publishSchema = z.object({ mode: z.enum(['schedule', 'queue']) });
export const cancelSchema = z.object({ reason: z.string().trim().min(3).max(300) });
export const flashSchema = z.object({
  enabled: z.boolean(),
  minutes: z.number().int().min(5).max(48 * 60).default(45),
});
export const reorderSchema = z.object({ ids: z.array(z.string().min(1)).min(1).max(200) });

export const adminAuctionListSchema = z.object({
  status: z.enum(['draft', 'queued', 'upcoming', 'live', 'completed', 'cancelled']).optional(),
  q: z.string().trim().max(120).optional(),
});

const page = {
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(25),
  q: z.string().trim().max(120).optional(),
};

export const usersQuerySchema = z.object({ ...page, status: z.enum(['active', 'suspended', 'deleted']).optional() });
export const updateUserSchema = z
  .object({
    status: z.enum(['active', 'suspended']),
    kycStatus: z.enum(['unverified', 'pending_review', 'verified']),
  })
  .partial();

export const paymentsQuerySchema = z.object({
  ...page,
  status: z.enum(['awaiting_provider', 'verified', 'failed', 'reconciliation_pending', 'refunded']).optional(),
});
export const refundSchema = z.object({ reason: z.string().trim().min(3).max(300) });

export const depositsQuerySchema = z.object({
  ...page,
  status: z.enum(['pending', 'approved', 'rejected']).optional(),
});
export const approveDepositSchema = z.object({ amountEtb: z.number().positive().max(100_000).optional() });
export const rejectDepositSchema = z.object({ reason: z.string().trim().min(3).max(300) });

export const bidsQuerySchema = z.object({
  ...page,
  auctionId: z.string().optional(),
  status: z.enum(['currently_unique', 'duplicate', 'won', 'not_won', 'closed_no_winner']).optional(),
  sort: z.enum(['amountAsc', 'amountDesc']).default('amountAsc'),
});

export const updateWinnerSchema = z
  .object({
    status: z.enum(['pending_audit', 'audited', 'delivered', 'collected']),
    published: z.boolean(),
    winnerDisplayLabel: z.string().trim().min(2).max(60),
    winnerCity: z.string().trim().max(60),
  })
  .partial();

export const supportQuerySchema = z.object({
  ...page,
  status: z.enum(['open', 'in_progress', 'resolved', 'closed']).optional(),
});
export const updateSupportSchema = z
  .object({
    status: z.enum(['open', 'in_progress', 'resolved', 'closed']),
    adminResponse: z.string().trim().max(4000),
  })
  .partial();

export const faqSchema = z.object({
  question: z.string().trim().min(5).max(300),
  answer: z.string().trim().min(5).max(4000),
  category: z.string().trim().min(2).max(60),
  sortOrder: z.number().int().min(0).max(10_000).default(0),
  published: z.boolean().default(true),
});
export const updateFaqSchema = z
  .object({
    question: z.string().trim().min(5).max(300),
    answer: z.string().trim().min(5).max(4000),
    category: z.string().trim().min(2).max(60),
    sortOrder: z.number().int().min(0).max(10_000),
    published: z.boolean(),
  })
  .partial();

export const broadcastSchema = z.object({
  title: z.string().trim().min(3).max(120),
  body: z.string().trim().min(3).max(500),
  type: z
    .enum(['auction_closing_soon', 'results_available', 'winner_announced', 'delivery_update'])
    .default('delivery_update'),
  audience: z.enum(['all', 'auction']).default('all'),
  auctionId: z.string().optional(),
});

export const adminLoginSchema = z.object({
  email: z.email().trim().toLowerCase(),
  password: z.string().min(1).max(200),
});
export const createAdminSchema = z.object({
  email: z.email().trim().toLowerCase(),
  fullName: z.string().trim().min(2).max(80),
  role: z.enum(['super_admin', 'operator', 'support']),
  password: z.string().min(10).max(200),
});
export const updateAdminSchema = z
  .object({
    fullName: z.string().trim().min(2).max(80),
    role: z.enum(['super_admin', 'operator', 'support']),
    active: z.boolean(),
    password: z.string().min(10).max(200),
  })
  .partial();

export const auditQuerySchema = z.object({
  page: page.page,
  pageSize: page.pageSize,
});
