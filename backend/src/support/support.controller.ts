import { Body, Controller, Get, Post } from '@nestjs/common';
import { CurrentUser, Public } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { asc, desc, eq, sql } from 'drizzle-orm';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { snake, toFaqDto, toSupportTicketDto } from '../common/dto.js';
import { newId } from '../common/ids.js';
import type { Database } from '../db/database.js';
import { faqs, supportTickets, type SupportTicketRow } from '../db/schema.js';

const createTicketSchema = z.object({
  category: z.enum(['paymentIssue', 'ticketOrBidIssue', 'winnerOrDelivery', 'accountVerification']),
  subject: z.string().trim().min(3).max(140),
  description: z.string().trim().min(10).max(4000),
  referenceCode: z.string().trim().max(60).optional(),
});

@Controller('support')
export class SupportController {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  @Public()
  @Get('faqs')
  async faqs() {
    const rows = await this.db.select().from(faqs).where(eq(faqs.published, true)).orderBy(asc(faqs.sortOrder));
    return rows.map(toFaqDto);
  }

  @CustomerOnly()
  @Get('tickets')
  async myTickets(@CurrentUser() me: Principal) {
    const rows = await this.db
      .select()
      .from(supportTickets)
      .where(eq(supportTickets.userId, me.id))
      .orderBy(desc(supportTickets.createdAt));
    return rows.map(toSupportTicketDto);
  }

  @CustomerOnly()
  @Post('tickets')
  async create(@CurrentUser() me: Principal, @Body({ schema: createTicketSchema }) body: z.infer<typeof createTicketSchema>) {
    const [{ n }] = await this.db.execute<{ n: string }>(sql`select nextval('support_ref_seq') as n`).then((r) => r.rows);
    const [row] = await this.db
      .insert(supportTickets)
      .values({
        id: newId('sup'),
        code: `SUP-${new Date().getFullYear()}-${n}`,
        userId: me.id,
        category: snake(body.category) as SupportTicketRow['category'],
        subject: body.subject,
        description: body.description,
        referenceCode: body.referenceCode || null,
      })
      .returning();
    return toSupportTicketDto(row);
  }
}
