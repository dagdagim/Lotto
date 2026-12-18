import { Controller, Get, Headers, HttpStatus } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { SkipThrottle } from '@nestjs/throttler';
import { timingSafeEqual } from 'node:crypto';
import { appError } from '../common/errors.js';
import { BackupService } from './backup.service.js';

/** Vercel Cron calls this nightly with `Authorization: Bearer $CRON_SECRET`. */
@Public()
@SkipThrottle()
@Controller('internal/backup')
export class BackupController {
  constructor(private readonly backups: BackupService) {}

  @Get('cron')
  cron(@Headers('authorization') authorization: string | undefined) {
    const secret = process.env.CRON_SECRET;
    const given = Buffer.from(authorization ?? '');
    const expected = Buffer.from(`Bearer ${secret}`);
    if (
      !secret ||
      given.length !== expected.length ||
      !timingSafeEqual(given, expected)
    ) {
      throw appError(
        HttpStatus.UNAUTHORIZED,
        'INVALID_CRON_SECRET',
        'Cron secret is invalid.',
      );
    }
    return this.backups.run();
  }
}
