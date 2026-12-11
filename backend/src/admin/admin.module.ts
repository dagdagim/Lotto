import { Module } from '@nestjs/common';
import { BiddingModule } from '../bidding/bidding.module.js';
import { LifecycleModule } from '../lifecycle/lifecycle.module.js';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { WalletModule } from '../wallet/wallet.module.js';
import { AdminAuctionsService } from './admin-auctions.service.js';
import { AdminOpsService } from './admin-ops.service.js';
import {
  AdminAccountsController,
  AdminAuctionsController,
  AdminAuthController,
  AdminContentController,
  AdminDashboardController,
  AdminPaymentsController,
  AdminUsersController,
  AdminWalletController,
} from './admin.controllers.js';
import { AuditService } from './audit.service.js';

@Module({
  imports: [BiddingModule, LifecycleModule, NotificationsModule, WalletModule],
  controllers: [
    AdminAuthController,
    AdminDashboardController,
    AdminAuctionsController,
    AdminUsersController,
    AdminPaymentsController,
    AdminContentController,
    AdminAccountsController,
    AdminWalletController,
  ],
  providers: [AdminAuctionsService, AdminOpsService, AuditService],
})
export class AdminModule {}
