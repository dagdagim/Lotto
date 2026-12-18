import { Module } from '@nestjs/common';
import { AuthController } from './auth.controller.js';
import { TelegramAuthController } from './telegram-auth.controller.js';
import { AuthService } from './auth.service.js';
import { JwtAuth } from './jwt-auth.provider.js';
import { OutboundMessages } from './outbound.js';

@Module({
  controllers: [AuthController, TelegramAuthController],
  providers: [AuthService, JwtAuth, OutboundMessages],
  exports: [OutboundMessages],
})
export class AuthModule {}
