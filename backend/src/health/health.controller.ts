import { Controller, Get, ServiceUnavailableException } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { sql } from 'drizzle-orm';
import type { Database } from '../db/database.js';

@Public()
@Controller('health')
export class HealthController {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  @Get()
  async check() {
    try {
      await this.db.execute(sql`select 1`);
    } catch {
      throw new ServiceUnavailableException({ statusCode: 503, code: 'DB_UNAVAILABLE', message: 'Database unreachable' });
    }
    return {
      status: 'ok',
      payments: process.env.PAYMENTS_MODE ?? 'sandbox',
      sms: process.env.SMS_MODE ?? 'console',
      time: new Date().toISOString(),
    };
  }
}
