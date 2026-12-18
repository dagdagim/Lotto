import { Module } from '@nestjs/common';
import { MiniAppBotController } from './miniapp-bot.controller.js';

@Module({ controllers: [MiniAppBotController] })
export class TelegramModule {}
