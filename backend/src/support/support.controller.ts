import { Body, Controller, Get, HttpStatus, Param, Post } from '@nestjs/common';
import { CurrentUser, Public } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, asc, desc, eq, sql } from 'drizzle-orm';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { snake, toFaqDto, toSupportTicketDto } from '../common/dto.js';
import { appError } from '../common/errors.js';
import { newId } from '../common/ids.js';
import type { Database } from '../db/database.js';
import {
  faqs,
  supportMessages,
  supportTickets,
  users,
  type SupportTicketRow,
} from '../db/schema.js';
import { SupportAlerts, type SupportAlert } from './support-alerts.js';
import { messagesByTicket, ticketsWithMessages } from './support-messages.js';

const createTicketSchema = z.object({
  category: z.enum([
    'paymentIssue',
    'ticketOrBidIssue',
    'winnerOrDelivery',
    'accountVerification',
  ]),
  subject: z.string().trim().min(3).max(140),
  description: z.string().trim().min(10).max(4000),
  referenceCode: z.string().trim().max(60).optional(),
});

const replySchema = z.object({ body: z.string().trim().min(1).max(4000) });

@Controller('support')
export class SupportController {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly alerts: SupportAlerts,
  ) {}

  @Public()
  @Get('faqs')
  async faqs() {
    const rows = await this.db
      .select()
      .from(faqs)
      .where(eq(faqs.published, true))
      .orderBy(asc(faqs.sortOrder));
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
    return ticketsWithMessages(this.db, rows);
  }

  @CustomerOnly()
  @Post('tickets')
  async create(
    @CurrentUser() me: Principal,
    @Body({ schema: createTicketSchema })
    body: z.infer<typeof createTicketSchema>,
  ) {
    const [{ n }] = await this.db
      .execute<{ n: string }>(sql`select nextval('support_ref_seq') as n`)
      .then((r) => r.rows);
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
    await this.alertAdmins(me.id, row, 'new_ticket', row.description);
    return toSupportTicketDto(row);
  }

  /** The member answers in their own ticket; it goes back to support's open queue. */
  @CustomerOnly()
  @Post('tickets/:code/messages')
  async reply(
    @CurrentUser() me: Principal,
    @Param('code') code: string,
    @Body({ schema: replySchema }) body: z.infer<typeof replySchema>,
  ) {
    const ticket = await this.db.transaction(async (tx) => {
      const [current] = await tx
        .select()
        .from(supportTickets)
        .where(
          and(eq(supportTickets.code, code), eq(supportTickets.userId, me.id)),
        )
        .for('update');
      if (!current)
        throw appError(
          HttpStatus.NOT_FOUND,
          'TICKET_NOT_FOUND',
          'Support request not found.',
        );
      await tx.insert(supportMessages).values({
        id: newId('msg'),
        ticketId: current.id,
        author: 'member',
        body: body.body,
      });
      const [updated] = await tx
        .update(supportTickets)
        .set({ status: 'open', updatedAt: new Date() })
        .where(eq(supportTickets.id, current.id))
        .returning();
      return updated;
    });
    await this.alertAdmins(me.id, ticket, 'member_reply', body.body);
    const messages = await messagesByTicket(this.db, [ticket.id]);
    return toSupportTicketDto(ticket, messages.get(ticket.id));
  }

  /** Awaited: a serverless instance may be frozen once the response is sent. */
  private async alertAdmins(
    userId: string,
    ticket: SupportTicketRow,
    kind: SupportAlert['kind'],
    text: string,
  ) {
    if (!this.alerts.enabled) return;
    try {
      const [member] = await this.db
        .select({ name: users.fullName, phone: users.phoneE164 })
        .from(users)
        .where(eq(users.id, userId));
      await this.alerts.send({
        kind,
        code: ticket.code,
        subject: ticket.subject,
        category: ticket.category,
        body: text,
        memberName: member?.name ?? null,
        memberPhone: member?.phone ?? null,
      });
    } catch {
      // The message is saved; a missed alert still shows in the admin's open queue.
    }
  }
}
