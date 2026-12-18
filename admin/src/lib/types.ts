export type Page<T> = { items: T[]; total: number; page: number; pageSize: number };

export type AdminRole = "super_admin" | "operator" | "support";
export type Admin = { id: string; email: string; fullName: string; role: AdminRole; active: boolean; lastLoginAt: string | null; createdAt: string };

export type AuctionStatus = "draft" | "queued" | "upcoming" | "live" | "completed" | "cancelled";
export type AuctionCategory = { slug: string; name: string };
export type Spec = { label: string; value: string };
export type Auction = {
  id: string;
  lotCode: string;
  title: string;
  subtitle: string;
  description: string;
  category: string;
  status: AuctionStatus;
  retailValueEtb: number;
  ticketPriceEtb: number;
  imageUrls: string[];
  condition: string;
  warrantySummary: string;
  specs: Spec[];
  opensAt: string;
  closesAt: string;
  createdAt: string;
  aggregateStats: { totalTicketsIssued: number; uniqueParticipantsCount: number };
  isFeatured: boolean;
  isAdminFlash: boolean;
  flashDurationMinutes: number | null;
  isSuperBid: boolean;
  winnerSummaryText: string | null;
  superRunMinutes: number | null;
  queuePosition: number | null;
  preFlashClosesAt: string | null;
  settledAt: string | null;
};

export type AuctionDetail = {
  auction: Auction;
  stats: { revenueEtb: number; distinctAmounts: number; uniqueAmounts: number; currentLowestUnique: string | null };
  distribution: { amount: string; count: number }[];
  recentBids: { id: string; amount: string; status: string; createdAt: string; ticketReference: string; userId: string; userName: string; userPhone: string }[];
};

export type Dashboard = {
  kpis: {
    activeUsers: number;
    newUsersToday: number;
    liveAuctions: number;
    queuedSuperBids: number;
    revenueTotalEtb: number;
    revenueTodayEtb: number;
    ticketsToday: number;
    pendingReconciliation: number;
    pendingDeposits?: number;
    openSupportTickets: number;
    winnersPendingAudit: number;
  };
  revenueByDay: { day: string; revenueEtb: number; tickets: number }[];
  recentPayments: { id: string; receiptId: string; status: PaymentStatus; method: string; createdAt: string; userName: string; auctionTitle: string }[];
  closingSoon: { id: string; lotCode: string; title: string; closesAt: string; ticketsIssued: number; isSuperBid: boolean; isAdminFlash: boolean }[];
};

export type ProductProfitability = {
  id: string;
  lotCode: string;
  title: string;
  category: string;
  status: AuctionStatus;
  retailValueEtb: number;
  verifiedRevenueEtb: number;
  refundedEtb: number;
  verifiedPayments: number;
  refundedPayments: number;
  estimatedProfitEtb: number | null;
};

export type PaymentStatus = "awaiting_provider" | "verified" | "failed" | "reconciliation_pending" | "refunded";
export type Payment = {
  id: string;
  receiptId: string;
  providerReference: string | null;
  method: string;
  status: PaymentStatus;
  amountEtb: number;
  bidAmount: string;
  failureReason: string | null;
  createdAt: string;
  verifiedAt: string | null;
  refundedAt: string | null;
  userId: string;
  userName: string;
  userPhone: string;
  auctionId: string;
  auctionTitle: string;
  ticketReference: string | null;
  ticketCount: number;
  bidAmounts: string[];
};

export type Bid = {
  id: string;
  amount: string;
  timesPicked: number;
  status: string;
  wasPreviouslyUnique: boolean;
  createdAt: string;
  ticketReference: string;
  userId: string;
  userName: string;
  userPhone: string;
  auctionId: string;
  auctionTitle: string;
  lotCode: string;
};

export type UserStatus = "active" | "suspended" | "deleted";
export type KycStatus = "unverified" | "pending_review" | "verified";
export type UserRow = {
  id: string;
  fullName: string;
  phoneE164: string;
  email: string | null;
  city: string;
  status: UserStatus;
  kycStatus: KycStatus;
  createdAt: string;
  bids: number;
  spentEtb: number;
};

export type SupportMessage = {
  id: string;
  author: "member" | "support";
  body: string;
  createdAt: string;
};

export type SupportTicket = {
  id: string;
  category: string;
  subject: string;
  description: string;
  createdAt: string;
  status: "open" | "in_progress" | "resolved" | "closed";
  statusLabel: string;
  referenceCode: string | null;
  adminResponse: string | null;
  respondedAt: string | null;
  /** The conversation after the opening question, oldest first. */
  messages?: SupportMessage[];
  userId?: string;
  userName?: string;
  userPhone?: string;
};

export type UserDetail = {
  user: UserRow & { phoneVerified: boolean; winnerPublicConsent: boolean; lastSeenAt: string | null; hasPassword: boolean };
  bids: { id: string; amount: string; status: string; createdAt: string; ticketReference: string; auctionId: string; auctionTitle: string }[];
  payments: { id: string; receiptId: string; status: PaymentStatus; method: string; bidAmount: string; createdAt: string; auctionTitle: string }[];
  supportTickets: SupportTicket[];
};

export type WinnerStatus = "pending_audit" | "audited" | "delivered" | "collected";
export type Winner = {
  id: string;
  auctionId: string;
  winningAmount: string;
  status: WinnerStatus;
  published: boolean;
  winnerDisplayLabel: string;
  winnerCity: string;
  publicConsent: boolean;
  totalVerifiedEntries: number;
  closedAt: string;
  lotCode: string;
  auctionTitle: string;
  image: string;
  retailValueEtb: number;
  userName: string | null;
  userPhone: string | null;
};

export type Faq = { id: string; question: string; answer: string; category: string; sortOrder: number; published: boolean };

export type AuditLog = {
  id: number;
  action: string;
  entityType: string;
  entityId: string | null;
  details: Record<string, unknown>;
  createdAt: string;
  adminEmail: string | null;
  adminName: string | null;
};

export type Deposit = {
  id: string;
  channel: "telebirr" | "cbe";
  amountEtb: number;
  approvedAmountEtb: number | null;
  transactionId: string | null;
  hasScreenshot: boolean;
  status: "pending" | "approved" | "rejected";
  rejectionReason: string | null;
  createdAt: string;
  reviewedAt: string | null;
  userId: string;
  userName: string;
  userPhone: string;
  userBalanceEtb: number;
};
