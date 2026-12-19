import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Patch,
  Post,
  Query,
  StreamableFile,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser, PasswordHasher, Public, TokenService } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { Throttle } from '@nestjs/throttler';
import { eq } from 'drizzle-orm';
import { randomBytes } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { extname, join } from 'node:path';
import { diskStorage, memoryStorage } from 'multer';
import { put } from '@vercel/blob';
import type { z } from 'zod';
import { AdminOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { BiddingService } from '../bidding/bidding.service.js';
import { toAdminDto } from '../common/dto.js';
import { appError } from '../common/errors.js';
import type { Database } from '../db/database.js';
import { admins } from '../db/schema.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { WalletService } from '../wallet/wallet.service.js';
import { AdminAuctionsService } from './admin-auctions.service.js';
import { AdminOpsService } from './admin-ops.service.js';
import * as s from './admin.schemas.js';
import { AuditService } from './audit.service.js';

type Admin = Extract<Principal, { kind: 'admin' }>;

/** Read when this file is imported: env.js has already loaded .env by then. */
const USE_BLOB = Boolean(process.env.BLOB_READ_WRITE_TOKEN);

function productFileName(originalName: string): string {
  return `${Date.now()}-${randomBytes(6).toString('hex')}${extname(originalName).toLowerCase() || '.jpg'}`;
}

// ---------------------------------------------------------------------------
// Sign-in
// ---------------------------------------------------------------------------

@Controller('admin/auth')
export class AdminAuthController {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly hasher: PasswordHasher,
    private readonly tokens: TokenService,
    private readonly audit: AuditService,
  ) {}

  @Public()
  @Post('login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  async login(@Body({ schema: s.adminLoginSchema }) body: z.infer<typeof s.adminLoginSchema>) {
    const [found] = await this.db.select().from(admins).where(eq(admins.email, body.email)).limit(1);
    const valid = await this.hasher.verify(body.password, found?.passwordHash);
    if (!valid || !found || !found.active) {
      throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_CREDENTIALS', 'Invalid email or password.');
    }
    await this.db.update(admins).set({ lastLoginAt: new Date() }).where(eq(admins.id, found.id));
    await this.audit.log(found.id, 'admin.sign_in', 'admin', found.id);
    const { accessToken, expiresIn } = await this.tokens.issue(found.id, { method: 'password' });
    const { passwordHash: _omit, ...safe } = found;
    return { accessToken, expiresIn, admin: toAdminDto(safe) };
  }

  @AdminOnly()
  @Get('me')
  me(@CurrentUser() me: Admin) {
    return toAdminDto(me.admin);
  }
}

// ---------------------------------------------------------------------------
// Dashboard
// ---------------------------------------------------------------------------

@AdminOnly()
@Controller('admin/dashboard')
export class AdminDashboardController {
  constructor(
    private readonly ops: AdminOpsService,
    private readonly wallet: WalletService,
  ) {}

  @Get()
  async dashboard() {
    const [dash, pendingDeposits] = await Promise.all([this.ops.dashboard(), this.wallet.pendingCount()]);
    return { ...dash, kpis: { ...dash.kpis, pendingDeposits } };
  }
}

// ---------------------------------------------------------------------------
// Auctions & Super Bid queue
// ---------------------------------------------------------------------------

@AdminOnly('super_admin', 'operator')
@Controller('admin')
export class AdminAuctionsController {
  constructor(
    private readonly auctions: AdminAuctionsService,
    private readonly audit: AuditService,
  ) {}

  @Get('auctions')
  list(@Query({ schema: s.adminAuctionListSchema }) q: z.infer<typeof s.adminAuctionListSchema>) {
    return this.auctions.list(q);
  }

  @Get('auction-categories')
  categories() {
    return this.auctions.listCategories();
  }

  @Post('auction-categories')
  async createCategory(
    @CurrentUser() me: Admin,
    @Body({ schema: s.createAuctionCategorySchema }) body: z.infer<typeof s.createAuctionCategorySchema>,
  ) {
    const created = await this.auctions.createCategory(body.name);
    await this.audit.log(me.id, 'auction_category.create', 'auction_category', created.slug, { name: created.name });
    return created;
  }

  @Post('auctions')
  async create(@CurrentUser() me: Admin, @Body({ schema: s.createAuctionSchema }) body: s.CreateAuction) {
    const { mode, ...input } = body;
    const created = await this.auctions.create(input, mode);
    await this.audit.log(me.id, 'auction.create', 'auction', created.id, { lotCode: created.lotCode, mode });
    return created;
  }

  @Get('super-bids')
  superBids() {
    return this.auctions.superBidLineup();
  }

  @Post('super-bids/reorder')
  @HttpCode(200)
  async reorder(@CurrentUser() me: Admin, @Body({ schema: s.reorderSchema }) body: z.infer<typeof s.reorderSchema>) {
    const lineup = await this.auctions.reorderQueue(body.ids);
    await this.audit.log(me.id, 'super_bid.reorder', 'auction', null, { ids: body.ids });
    return lineup;
  }

  @Get('auctions/:id')
  detail(@Param('id') id: string) {
    return this.auctions.detail(id);
  }

  @Patch('auctions/:id')
  async update(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.updateAuctionSchema }) body: s.UpdateAuction) {
    const updated = await this.auctions.update(id, body);
    await this.audit.log(me.id, 'auction.update', 'auction', id, { fields: Object.keys(body) });
    return updated;
  }

  @Post('auctions/:id/publish')
  @HttpCode(200)
  async publish(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.publishSchema }) body: z.infer<typeof s.publishSchema>) {
    const updated = await this.auctions.publish(id, body.mode);
    await this.audit.log(me.id, 'auction.publish', 'auction', id, { mode: body.mode });
    return updated;
  }

  @Post('auctions/:id/close')
  @HttpCode(200)
  async close(@CurrentUser() me: Admin, @Param('id') id: string) {
    const updated = await this.auctions.closeNow(id);
    await this.audit.log(me.id, 'auction.close_now', 'auction', id, { summary: updated.winnerSummaryText });
    return updated;
  }

  @Post('auctions/:id/cancel')
  @HttpCode(200)
  async cancel(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.cancelSchema }) body: z.infer<typeof s.cancelSchema>) {
    const result = await this.auctions.cancel(id, body.reason);
    await this.audit.log(me.id, 'auction.cancel', 'auction', id, { reason: body.reason, refunded: result.refundedPayments });
    return result;
  }

  @Post('auctions/:id/flash')
  @HttpCode(200)
  async flash(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.flashSchema }) body: z.infer<typeof s.flashSchema>) {
    const updated = await this.auctions.setFlash(id, body.enabled, body.minutes);
    await this.audit.log(me.id, body.enabled ? 'auction.flash_on' : 'auction.flash_off', 'auction', id, { minutes: body.minutes });
    return updated;
  }

  @Delete('auctions/:id')
  @HttpCode(204)
  async remove(@CurrentUser() me: Admin, @Param('id') id: string) {
    await this.auctions.remove(id);
    await this.audit.log(me.id, 'auction.delete', 'auction', id);
  }

  /**
   * Product photo upload. Returns a path served at /uploads/..., or with
   * BLOB_READ_WRITE_TOKEN set (Vercel, no persistent disk) a Vercel Blob URL.
   */
  @Post('uploads')
  @UseInterceptors(
    FileInterceptor('file', {
      // Vercel functions reject request bodies over 4.5 MB.
      limits: { fileSize: (USE_BLOB ? 4 : 6) * 1024 * 1024 },
      fileFilter: (_req, file, cb) => cb(null, /^image\/(jpeg|png|webp)$/.test(file.mimetype)),
      storage: USE_BLOB
        ? memoryStorage()
        : diskStorage({
            destination: (_req, _file, cb) => {
              const dir = join(process.cwd(), 'uploads', 'products');
              mkdirSync(dir, { recursive: true });
              cb(null, dir);
            },
            filename: (_req, file, cb) => cb(null, productFileName(file.originalname)),
          }),
    }),
  )
  async upload(@CurrentUser() me: Admin, @UploadedFile() file: Express.Multer.File | undefined) {
    if (!file) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_IMAGE', `Upload a JPEG, PNG or WebP image up to ${USE_BLOB ? 4 : 6} MB.`);
    }
    const url = USE_BLOB
      ? (await put(`products/${productFileName(file.originalname)}`, file.buffer, { access: 'public', contentType: file.mimetype })).url
      : `/uploads/products/${file.filename}`;
    await this.audit.log(me.id, 'upload.image', 'upload', null, { url, size: file.size });
    return { url };
  }
}

// ---------------------------------------------------------------------------
// Users, payments, bids
// ---------------------------------------------------------------------------

@AdminOnly()
@Controller('admin/users')
export class AdminUsersController {
  constructor(
    private readonly ops: AdminOpsService,
    private readonly audit: AuditService,
  ) {}

  @Get()
  list(@Query({ schema: s.usersQuerySchema }) q: z.infer<typeof s.usersQuerySchema>) {
    return this.ops.users(q);
  }

  @Get(':id')
  detail(@Param('id') id: string) {
    return this.ops.userDetail(id);
  }

  @AdminOnly('super_admin', 'operator')
  @Patch(':id')
  async update(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.updateUserSchema }) body: z.infer<typeof s.updateUserSchema>) {
    const result = await this.ops.updateUser(id, body);
    await this.audit.log(me.id, 'user.update', 'user', id, body);
    return result;
  }
}

@AdminOnly()
@Controller('admin')
export class AdminPaymentsController {
  constructor(
    private readonly ops: AdminOpsService,
    private readonly bidding: BiddingService,
    private readonly audit: AuditService,
  ) {}

  @Get('payments')
  payments(@Query({ schema: s.paymentsQuerySchema }) q: z.infer<typeof s.paymentsQuerySchema>) {
    return this.ops.payments(q);
  }

  @Get('profitability')
  profitability() {
    return this.ops.profitability();
  }

  @AdminOnly('super_admin', 'operator')
  @Post('payments/:id/retry')
  @HttpCode(200)
  async retry(@CurrentUser() me: Admin, @Param('id') id: string) {
    const result = await this.bidding.retryIssuance(id);
    await this.audit.log(me.id, 'payment.retry_issuance', 'payment', id, {
      tickets: result.bids.map((bid) => bid.ticketReference),
    });
    return result;
  }

  @AdminOnly('super_admin', 'operator')
  @Post('payments/:id/refund')
  @HttpCode(200)
  async refund(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.refundSchema }) body: z.infer<typeof s.refundSchema>) {
    const result = await this.bidding.refund(id, body.reason);
    await this.audit.log(me.id, 'payment.refund', 'payment', id, { reason: body.reason });
    return result;
  }

  @Get('bids')
  bids(@Query({ schema: s.bidsQuerySchema }) q: z.infer<typeof s.bidsQuerySchema>) {
    return this.ops.bids(q);
  }
}

// ---------------------------------------------------------------------------
// Winners, support, FAQs, notifications
// ---------------------------------------------------------------------------

@AdminOnly()
@Controller('admin')
export class AdminContentController {
  constructor(
    private readonly ops: AdminOpsService,
    private readonly notifications: NotificationsService,
    private readonly audit: AuditService,
  ) {}

  @Get('winners')
  winners() {
    return this.ops.winners();
  }

  @AdminOnly('super_admin', 'operator')
  @Patch('winners/:id')
  async updateWinner(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.updateWinnerSchema }) body: z.infer<typeof s.updateWinnerSchema>) {
    const result = await this.ops.updateWinner(id, body);
    await this.audit.log(me.id, 'winner.update', 'winner', id, body);
    return result;
  }

  @Get('support/tickets')
  support(@Query({ schema: s.supportQuerySchema }) q: z.infer<typeof s.supportQuerySchema>) {
    return this.ops.supportTickets(q);
  }

  @Patch('support/tickets/:code')
  async updateSupport(@CurrentUser() me: Admin, @Param('code') code: string, @Body({ schema: s.updateSupportSchema }) body: z.infer<typeof s.updateSupportSchema>) {
    const result = await this.ops.updateSupportTicket(code, body, me.id);
    await this.audit.log(me.id, 'support.update', 'support_ticket', code, { status: body.status, replied: body.adminResponse !== undefined });
    return result;
  }

  @Get('faqs')
  faqs() {
    return this.ops.faqs();
  }

  @Post('faqs')
  async createFaq(@CurrentUser() me: Admin, @Body({ schema: s.faqSchema }) body: z.infer<typeof s.faqSchema>) {
    const row = await this.ops.createFaq(body);
    await this.audit.log(me.id, 'faq.create', 'faq', row.id);
    return row;
  }

  @Patch('faqs/:id')
  async updateFaq(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.updateFaqSchema }) body: z.infer<typeof s.updateFaqSchema>) {
    const row = await this.ops.updateFaq(id, body);
    await this.audit.log(me.id, 'faq.update', 'faq', id);
    return row;
  }

  @Delete('faqs/:id')
  @HttpCode(204)
  async deleteFaq(@CurrentUser() me: Admin, @Param('id') id: string) {
    await this.ops.deleteFaq(id);
    await this.audit.log(me.id, 'faq.delete', 'faq', id);
  }

  @AdminOnly('super_admin', 'operator')
  @Post('notifications/broadcast')
  @HttpCode(200)
  async broadcast(@CurrentUser() me: Admin, @Body({ schema: s.broadcastSchema }) body: z.infer<typeof s.broadcastSchema>) {
    if (body.audience === 'auction' && !body.auctionId) {
      throw appError(HttpStatus.BAD_REQUEST, 'AUCTION_REQUIRED', 'Choose the auction whose participants to notify.');
    }
    const targets = body.audience === 'auction' ? await this.ops.auctionParticipantIds(body.auctionId!) : undefined;
    const sent = await this.notifications.broadcast(
      { type: body.type, title: body.title, body: body.body, auctionId: body.auctionId ?? null },
      targets,
    );
    await this.audit.log(me.id, 'notification.broadcast', 'notification', null, { title: body.title, audience: body.audience, sent });
    return { sent };
  }
}

// ---------------------------------------------------------------------------
// Admin accounts & audit log (super admins)
// ---------------------------------------------------------------------------

@AdminOnly('super_admin')
@Controller('admin')
export class AdminAccountsController {
  constructor(
    private readonly ops: AdminOpsService,
    private readonly audit: AuditService,
  ) {}

  @Get('admins')
  list() {
    return this.ops.admins();
  }

  @Post('admins')
  async create(@CurrentUser() me: Admin, @Body({ schema: s.createAdminSchema }) body: z.infer<typeof s.createAdminSchema>) {
    const created = await this.ops.createAdmin(body);
    await this.audit.log(me.id, 'admin.create', 'admin', created.id, { email: created.email, role: created.role });
    return created;
  }

  @Patch('admins/:id')
  async update(@CurrentUser() me: Admin, @Param('id') id: string, @Body({ schema: s.updateAdminSchema }) body: z.infer<typeof s.updateAdminSchema>) {
    const updated = await this.ops.updateAdmin(me.id, id, body);
    await this.audit.log(me.id, 'admin.update', 'admin', id, { role: body.role, active: body.active, passwordChanged: Boolean(body.password) });
    return updated;
  }

  @Get('audit-logs')
  auditLogs(@Query({ schema: s.auditQuerySchema }) q: z.infer<typeof s.auditQuerySchema>) {
    return this.audit.list(q);
  }
}

// ---------------------------------------------------------------------------
// Geez Wallet deposits (manual Telebirr / CBE top-ups)
// ---------------------------------------------------------------------------

@AdminOnly()
@Controller('admin/wallet')
export class AdminWalletController {
  constructor(
    private readonly wallet: WalletService,
    private readonly audit: AuditService,
  ) {}

  @Get('deposits')
  deposits(@Query({ schema: s.depositsQuerySchema }) q: z.infer<typeof s.depositsQuerySchema>) {
    return this.wallet.listDeposits(q);
  }

  /** The member's transfer screenshot, for the reviewer only. */
  @Get('deposits/:id/screenshot')
  async screenshot(@Param('id') id: string) {
    const shot = await this.wallet.screenshot(id);
    return new StreamableFile(shot.data, { type: shot.mime, disposition: 'inline' });
  }

  @AdminOnly('super_admin', 'operator')
  @Post('deposits/:id/approve')
  @HttpCode(200)
  async approve(
    @CurrentUser() me: Admin,
    @Param('id') id: string,
    @Body({ schema: s.approveDepositSchema }) body: z.infer<typeof s.approveDepositSchema>,
  ) {
    const deposit = await this.wallet.approve(id, me.id, body.amountEtb);
    await this.audit.log(me.id, 'wallet.deposit_approve', 'wallet_deposit', id, {
      claimedEtb: deposit.amountEtb,
      creditedEtb: deposit.approvedAmountEtb,
    });
    return deposit;
  }

  @AdminOnly('super_admin', 'operator')
  @Post('deposits/:id/reject')
  @HttpCode(200)
  async reject(
    @CurrentUser() me: Admin,
    @Param('id') id: string,
    @Body({ schema: s.rejectDepositSchema }) body: z.infer<typeof s.rejectDepositSchema>,
  ) {
    const deposit = await this.wallet.reject(id, me.id, body.reason);
    await this.audit.log(me.id, 'wallet.deposit_reject', 'wallet_deposit', id, { reason: body.reason });
    return deposit;
  }
}
