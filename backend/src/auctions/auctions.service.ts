import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, asc, desc, eq, ilike, inArray, or, type SQL } from 'drizzle-orm';
import { camel, snake, toAuctionDto } from '../common/dto.js';
import type { Database } from '../db/database.js';
import { auctionCategories, auctions } from '../db/schema.js';

export type PublicAuctionQuery = {
  status?: 'live' | 'upcoming' | 'completed';
  category?: string;
  sort?: 'endingSoon' | 'newest' | 'highestRetailValue' | 'mostActive';
  q?: string;
};

const PUBLIC_STATUSES = ['live', 'upcoming', 'completed'] as const;

@Injectable()
export class AuctionsService {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  async listCategories() {
    const rows = await this.db.select().from(auctionCategories).orderBy(asc(auctionCategories.name));
    return rows.map(({ slug, name }) => ({ slug: camel(slug), name }));
  }

  async list(query: PublicAuctionQuery) {
    const filters: SQL[] = [
      query.status ? eq(auctions.status, query.status) : inArray(auctions.status, [...PUBLIC_STATUSES]),
    ];
    if (query.category && query.category !== 'all') {
      filters.push(eq(auctions.category, snake(query.category)));
    }
    if (query.q) {
      const like = `%${query.q}%`;
      filters.push(or(ilike(auctions.title, like), ilike(auctions.subtitle, like), ilike(auctions.lotCode, like))!);
    }
    const order = {
      endingSoon: [asc(auctions.closesAt)],
      newest: [desc(auctions.createdAt)],
      highestRetailValue: [desc(auctions.retailValueEtb)],
      mostActive: [desc(auctions.ticketsIssued)],
    }[query.sort ?? 'endingSoon'];

    const rows = await this.db
      .select({ auction: auctions, categoryName: auctionCategories.name })
      .from(auctions)
      .innerJoin(auctionCategories, eq(auctionCategories.slug, auctions.category))
      .where(and(...filters))
      .orderBy(...order)
      .limit(200);
    const now = new Date();
    return rows.map(({ auction, categoryName }) => ({
      ...toAuctionDto(auction, now),
      categoryName,
    }));
  }

  async findOne(id: string) {
    const [row] = await this.db
      .select({ auction: auctions, categoryName: auctionCategories.name })
      .from(auctions)
      .innerJoin(auctionCategories, eq(auctionCategories.slug, auctions.category))
      .where(and(eq(auctions.id, id), inArray(auctions.status, [...PUBLIC_STATUSES])))
      .limit(1);
    if (!row) throw new NotFoundException({ statusCode: 404, code: 'AUCTION_NOT_FOUND', message: 'Auction not found' });
    return { ...toAuctionDto(row.auction), categoryName: row.categoryName };
  }
}
