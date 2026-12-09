import { Controller, Get, Param, Query } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { z } from 'zod';
import { AuctionsService } from './auctions.service.js';

const listSchema = z.object({
  status: z.enum(['live', 'upcoming', 'completed']).optional(),
  category: z.string().trim().max(60).optional(),
  sort: z.enum(['endingSoon', 'newest', 'highestRetailValue', 'mostActive']).optional(),
  q: z.string().trim().max(120).optional(),
});

/** Public catalogue: approved fields and aggregate counts only. */
@Public()
@Controller('auctions')
export class AuctionsController {
  constructor(private readonly auctions: AuctionsService) {}

  @Get()
  list(@Query({ schema: listSchema }) query: z.infer<typeof listSchema>) {
    return this.auctions.list(query);
  }

  @Get('categories')
  categories() {
    return this.auctions.listCategories();
  }

  @Get(':id')
  findOne(@Param('id') id: string) {
    return this.auctions.findOne(id);
  }
}
