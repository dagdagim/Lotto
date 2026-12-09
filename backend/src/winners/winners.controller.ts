import { Controller, Get } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, desc, eq } from 'drizzle-orm';
import { toWinnerDto } from '../common/dto.js';
import type { Database } from '../db/database.js';
import { auctions, winners } from '../db/schema.js';

/** Audited, published results only; never competitors' bids. */
@Public()
@Controller('winners')
export class WinnersController {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  @Get()
  async list() {
    const rows = await this.db
      .select({ w: winners, a: auctions })
      .from(winners)
      .innerJoin(auctions, eq(auctions.id, winners.auctionId))
      .where(and(eq(winners.published, true)))
      .orderBy(desc(winners.closedAt))
      .limit(100);
    return rows.map((r) => toWinnerDto(r.w, r.a));
  }
}
