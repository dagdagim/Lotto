import { Module } from '@nestjs/common';
import { BiddingModule } from '../bidding/bidding.module.js';
import { LifecycleModule } from '../lifecycle/lifecycle.module.js';
import { NotificationsModule } from '../notifications/notifications.module.js';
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
} from './admin.controllers.js';
import { AuditService } from './audit.service.js';

@Module({
  imports: [BiddingModule, LifecycleModule, NotificationsModule],
  controllers: [
    AdminAuthController,
    AdminDashboardController,
    AdminAuctionsController,
    AdminUsersController,
    AdminPaymentsController,
    AdminContentController,
    AdminAccountsController,
  ],
  providers: [AdminAuctionsService, AdminOpsService, AuditService],
})
export class AdminModule {}
