import type {
  AuctionRow,
  BidEntryRow,
  FaqRow,
  NotificationRow,
  PaymentIntentRow,
  SupportMessageRow,
  SupportTicketRow,
  WinnerRow,
} from '../db/schema.js';
import type { SafeAdmin, SafeUser } from '../auth/principal.js';
import { canonicalAmount } from './money.js';
import { isFreePosition } from '../bidding/loyalty.js';

/** snake_case enum value -> the camelCase name the Flutter enums use. */
export function camel(value: string): string {
  return value.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase());
}

/** camelCase API value -> snake_case database enum value. */
export function snake(value: string): string {
  return value.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`);
}

const NEW_WINDOW_MS = 3 * 24 * 3600 * 1000;

export function toUserDto(u: SafeUser) {
  return {
    id: u.id,
    fullName: u.fullName,
    phoneE164: u.phoneE164,
    email: u.email,
    city: u.city,
    phoneVerified: u.phoneVerified,
    kycStatus: camel(u.kycStatus),
    winnerPublicConsent: u.winnerPublicConsent,
    notificationPreferences: {
      bidStatusAlerts: u.notifyBidStatus,
      closingSoonAlerts: u.notifyClosingSoon,
      winnerAnnouncements: u.notifyWinners,
      paymentAndDelivery: u.notifyPayments,
    },
  };
}

export function toAdminDto(a: SafeAdmin) {
  return {
    id: a.id,
    email: a.email,
    fullName: a.fullName,
    role: a.role,
    active: a.active,
    lastLoginAt: a.lastLoginAt,
    createdAt: a.createdAt,
  };
}

/** Public auction: approved fields and aggregate counts only. */
export function toAuctionDto(a: AuctionRow, now = new Date()) {
  return {
    id: a.id,
    lotCode: a.lotCode,
    title: a.title,
    subtitle: a.subtitle,
    description: a.description,
    category: camel(a.category),
    status: a.status,
    retailValueEtb: a.retailValueEtb,
    ticketPriceEtb: a.ticketPriceMinor / 100,
    imageUrls: a.images,
    condition: a.condition,
    warrantySummary: a.warrantySummary,
    specs: a.specs,
    opensAt: a.opensAt,
    closesAt: a.closesAt,
    createdAt: a.createdAt,
    aggregateStats: {
      totalTicketsIssued: a.ticketsIssued,
      uniqueParticipantsCount: a.participantsCount,
      isDemoEstimate: false,
    },
    isFeatured: a.isFeatured,
    isNew: now.getTime() - a.createdAt.getTime() < NEW_WINDOW_MS,
    isAdminFlash: a.isAdminFlash,
    flashDurationMinutes: a.flashMinutes,
    isSuperBid: a.isSuperBid,
    winnerSummaryText: a.winnerSummaryText,
  };
}

/** Admin view adds internal scheduling fields. */
export function toAdminAuctionDto(a: AuctionRow) {
  return {
    ...toAuctionDto(a),
    superRunMinutes: a.superRunMinutes,
    queuePosition: a.queuePosition,
    preFlashClosesAt: a.preFlashClosesAt,
    settledAt: a.settledAt,
    updatedAt: a.updatedAt,
    ticketPriceMinor: a.ticketPriceMinor,
  };
}

export const PAYMENT_METHOD_LABELS: Record<PaymentIntentRow['method'], string> = {
  telebirr: 'Telebirr',
  cbe_birr: 'CBE Birr',
  chapa: 'Chapa Instant Pay',
  bank_card: 'Visa / Mastercard',
  wallet: 'Geez Wallet',
};

export type BidJoinRow = {
  bid: BidEntryRow;
  ticketReference: string;
  receiptId: string;
  method: PaymentIntentRow['method'];
  /** What this ticket actually cost. */
  paidMinor: number;
  auction: Pick<AuctionRow, 'id' | 'title' | 'images' | 'closesAt' | 'status'>;
  /** Set once the lot was settled with a winner. */
  winningAmount: string | null;
  /** 1-based position among the member's tickets on this lot. */
  ticketPosition?: number;
};

export function toBidDto(r: BidJoinRow) {
  return {
    id: r.bid.id,
    auctionId: r.auction.id,
    auctionTitle: r.auction.title,
    auctionImage: r.auction.images[0] ?? '',
    ticketReference: r.ticketReference,
    receiptId: r.receiptId,
    amount: canonicalAmount(r.bid.amount),
    ticketPriceEtb: isFreePosition(r.ticketPosition ?? 0) ? 0 : r.paidMinor / 100,
    /** Every 10th ticket on a lot is free. */
    isFree: isFreePosition(r.ticketPosition ?? 0),
    ticketPosition: r.ticketPosition ?? null,
    status: r.bid.status.toUpperCase(),
    submittedAt: r.bid.createdAt,
    auctionClosesAt: r.auction.closesAt,
    wasPreviouslyUnique: r.bid.wasPreviouslyUnique,
    statusUpdatedAt: r.bid.statusUpdatedAt,
    paymentMethodLabel: PAYMENT_METHOD_LABELS[r.method],
    /** The lot's winning number, once it closed with a winner; null before then or without one. */
    winningAmount: r.winningAmount === null ? null : canonicalAmount(r.winningAmount),
    /** True once the lot has closed and been settled (with or without a winner). */
    auctionSettled: r.auction.status === 'completed',
  };
}

const RECEIPT_STATUS: Record<PaymentIntentRow['status'], string> = {
  awaiting_provider: 'pendingReconciliation',
  verified: 'verified',
  failed: 'failed',
  reconciliation_pending: 'pendingReconciliation',
  refunded: 'refunded',
};

export function toReceiptDto(
  p: PaymentIntentRow,
  auctionTitle: string,
  ticketReferences: string[],
) {
  return {
    receiptId: p.receiptId,
    providerReference: p.providerReference ?? '',
    ticketReference: ticketReferences[0] ?? '',
    ticketReferences,
    auctionId: p.auctionId,
    auctionTitle,
    amountPaidEtb: p.amountMinor / 100,
    paymentMethod: PAYMENT_METHOD_LABELS[p.method],
    status: RECEIPT_STATUS[p.status],
    issuedAt: p.verifiedAt ?? p.createdAt,
  };
}

export function toNotificationDto(n: NotificationRow) {
  return {
    id: n.id,
    type: camel(n.type),
    title: n.title,
    body: n.body,
    createdAt: n.createdAt,
    isRead: n.isRead,
    auctionId: n.auctionId,
    ticketReference: n.ticketReference,
  };
}

const SUPPORT_STATUS_LABELS: Record<SupportTicketRow['status'], string> = {
  open: 'Open • Assigned to Payments & Integrity Team',
  in_progress: 'In progress • An agent is working on it',
  resolved: 'Resolved',
  closed: 'Closed',
};

export function toSupportTicketDto(t: SupportTicketRow, messages: SupportMessageRow[] = []) {
  return {
    id: t.code,
    category: camel(t.category),
    subject: t.subject,
    description: t.description,
    createdAt: t.createdAt,
    status: t.status,
    statusLabel: SUPPORT_STATUS_LABELS[t.status],
    referenceCode: t.referenceCode,
    /** The latest support reply; older app versions show only this. */
    adminResponse: t.adminResponse,
    respondedAt: t.respondedAt,
    /** The conversation after the opening question (`description`), oldest first. */
    messages: messages.map((m) => ({ id: m.id, author: m.author, body: m.body, createdAt: m.createdAt })),
  };
}

export function toFaqDto(f: FaqRow) {
  return { id: f.id, question: f.question, answer: f.answer, category: f.category };
}

const WINNER_STATUS_LABELS: Record<WinnerRow['status'], string> = {
  pending_audit: 'Pending audit',
  audited: 'Audited • Verified',
  delivered: 'Audited • Delivered',
  collected: 'Audited • Collected',
};

export function toWinnerDto(
  w: WinnerRow,
  a: Pick<AuctionRow, 'lotCode' | 'title' | 'images' | 'retailValueEtb'>,
) {
  return {
    id: w.id,
    auctionId: w.auctionId,
    lotCode: a.lotCode,
    productTitle: a.title,
    productImage: a.images[0] ?? '',
    retailValueEtb: a.retailValueEtb,
    winningBid: canonicalAmount(w.winningAmount),
    officialStatusLabel: WINNER_STATUS_LABELS[w.status],
    closedAt: w.closedAt,
    winnerDisplayLabel: w.publicConsent ? w.winnerDisplayLabel : 'Protected Winner',
    winnerCity: w.winnerCity,
    totalVerifiedEntries: w.totalVerifiedEntries,
    hasWinnerPublicConsent: w.publicConsent,
  };
}

/** "Selamawit Bekele" -> "Selamawit B." */
export function publicWinnerLabel(fullName: string): string {
  const parts = fullName.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'Verified Winner';
  if (parts.length === 1) return parts[0];
  return `${parts[0]} ${parts[parts.length - 1][0].toUpperCase()}.`;
}
