import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { DepositAlerts } from './deposit-alerts.js';
import { WalletController } from './wallet.controller.js';
import { WalletService } from './wallet.service.js';

@Module({
  imports: [NotificationsModule],
  controllers: [WalletController],
  providers: [WalletService, DepositAlerts],
  exports: [WalletService],
})
export class WalletModule {}
