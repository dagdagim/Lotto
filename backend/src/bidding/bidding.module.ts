import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { WalletModule } from '../wallet/wallet.module.js';
import { BiddingController } from './bidding.controller.js';
import { BiddingService } from './bidding.service.js';
import { PaymentGateway } from './payment-gateway.js';

@Module({
  imports: [NotificationsModule, WalletModule],
  controllers: [BiddingController],
  providers: [BiddingService, PaymentGateway],
  exports: [BiddingService],
})
export class BiddingModule {}
