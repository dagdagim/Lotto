import { Module } from '@nestjs/common';
import { SupportAlerts } from './support-alerts.js';
import { SupportController } from './support.controller.js';

@Module({ controllers: [SupportController], providers: [SupportAlerts] })
export class SupportModule {}
