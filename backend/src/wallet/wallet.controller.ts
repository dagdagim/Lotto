import { Body, Controller, Get, HttpStatus, Post, UploadedFile, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '@nestjs/authentication';
import { Throttle } from '@nestjs/throttler';
import { memoryStorage } from 'multer';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { appError } from '../common/errors.js';
import { WalletService } from './wallet.service.js';

/** Screenshots are kept in the database; the app shrinks them before upload. */
export const MAX_SCREENSHOT_BYTES = 3 * 1024 * 1024;

const depositSchema = z.object({
  channel: z.enum(['telebirr', 'cbe']),
  amountEtb: z.coerce.number(),
  transactionId: z
    .string()
    .trim()
    .max(64)
    .regex(/^[\w-]*$/, 'Use only the letters and numbers of the transaction ID.')
    .optional(),
});

@CustomerOnly()
@Controller('wallet')
export class WalletController {
  constructor(private readonly wallet: WalletService) {}

  /** Balance, where to send money, and the member's deposits and wallet history. */
  @Get('me')
  me(@CurrentUser() me: Principal) {
    return this.wallet.summary(me.id);
  }

  /**
   * Claims a top-up: multipart with `channel`, `amountEtb`, and a
   * `transactionId` and/or a `screenshot` image. An admin approves it.
   */
  @Post('deposits')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @UseInterceptors(
    FileInterceptor('screenshot', {
      storage: memoryStorage(),
      limits: { fileSize: MAX_SCREENSHOT_BYTES, files: 1 },
      fileFilter: (_req, file, cb) => cb(null, /^image\/(jpeg|png|webp)$/.test(file.mimetype)),
    }),
  )
  deposit(
    @CurrentUser() me: Principal,
    @Body({ schema: depositSchema }) body: z.infer<typeof depositSchema>,
    @UploadedFile() file: Express.Multer.File | undefined,
  ) {
    if (file && !file.buffer?.length) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_IMAGE', 'The screenshot could not be read. Choose a JPEG or PNG image.');
    }
    return this.wallet.createDeposit(me.id, {
      channel: body.channel,
      amountEtb: body.amountEtb,
      transactionId: body.transactionId,
      screenshot: file ? { data: file.buffer, mime: file.mimetype } : undefined,
    });
  }
}
