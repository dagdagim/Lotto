import { Module } from '@nestjs/common';
import { WinnersController } from './winners.controller.js';

@Module({ controllers: [WinnersController] })
export class WinnersModule {}
