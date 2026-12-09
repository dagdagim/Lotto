import { Controller, Get, Headers, HttpCode, HttpStatus, Post, Req, type RawBodyRequest } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { SkipThrottle } from '@nestjs/throttler';
import { inArray } from 'drizzle-orm';
import type { Request } from 'express';
import { timingSafeEqual } from 'node:crypto';
import { appError } from '../common/errors.js';
import type { Database } from '../db/database.js';
import { auctions } from '../db/schema.js';
import { LifecycleService } from './lifecycle.service.js';
import { tickUrl, verifyQStashSignature } from './qstash.js';
import { WakeupScheduler } from './wakeup-scheduler.js';

/**
 * Wake-ups for serverless hosts, which have no timer of their own:
 * QStash calls `tick` at each booked moment (see WakeupScheduler), and the
 * platform's daily cron calls `cron` to book wake-ups that were more than
 * QStash's 7-day limit away, and as a safety net.
 */
@Public()
@SkipThrottle()
@Controller('internal/lifecycle')
export class LifecycleController {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly lifecycle: LifecycleService,
    private readonly wakeups: WakeupScheduler,
  ) {}

  @Post('tick')
  @HttpCode(HttpStatus.NO_CONTENT)
  async tick(@Req() req: RawBodyRequest<Request>, @Headers('upstash-signature') signature: string | undefined) {
    const url = tickUrl();
    if (!url || !verifyQStashSignature(signature, req.rawBody ?? Buffer.alloc(0), url)) {
      throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_SIGNATURE', 'Wake-up signature is invalid.');
    }
    await this.lifecycle.runOnce();
  }

  /** Vercel Cron sends `Authorization: Bearer $CRON_SECRET`. */
  @Get('cron')
  async cron(@Headers('authorization') authorization: string | undefined) {
    const secret = process.env.CRON_SECRET;
    const given = Buffer.from(authorization ?? '');
    const expected = Buffer.from(`Bearer ${secret}`);
    if (!secret || given.length !== expected.length || !timingSafeEqual(given, expected)) {
      throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_CRON_SECRET', 'Cron secret is invalid.');
    }
    await this.lifecycle.runOnce();
    const lots = await this.db.select().from(auctions).where(inArray(auctions.status, ['upcoming', 'live']));
    for (const lot of lots) await this.wakeups.scheduleFor(lot);
    return { scheduled: lots.length };
  }
}
