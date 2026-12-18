import { asc, inArray } from 'drizzle-orm';
import { toSupportTicketDto } from '../common/dto.js';
import type { Database } from '../db/database.js';
import {
  supportMessages,
  type SupportMessageRow,
  type SupportTicketRow,
} from '../db/schema.js';

/** Messages of each ticket, oldest first. */
export async function messagesByTicket(
  db: Database,
  ticketIds: string[],
): Promise<Map<string, SupportMessageRow[]>> {
  const byTicket = new Map<string, SupportMessageRow[]>();
  if (ticketIds.length === 0) return byTicket;
  const rows = await db
    .select()
    .from(supportMessages)
    .where(inArray(supportMessages.ticketId, ticketIds))
    .orderBy(asc(supportMessages.createdAt), asc(supportMessages.id));
  for (const row of rows) {
    const list = byTicket.get(row.ticketId);
    if (list) list.push(row);
    else byTicket.set(row.ticketId, [row]);
  }
  return byTicket;
}

/** Ticket DTOs with their conversations, in the order given. */
export async function ticketsWithMessages(
  db: Database,
  tickets: SupportTicketRow[],
) {
  const messages = await messagesByTicket(
    db,
    tickets.map((t) => t.id),
  );
  return tickets.map((t) => toSupportTicketDto(t, messages.get(t.id)));
}
