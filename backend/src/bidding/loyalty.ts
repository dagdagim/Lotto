/**
 * Loyalty: every 10th ticket a member holds on a lot is free (the 10th, 20th,
 * 30th, ...). Positions follow ticket issue order (`ticket_ref_seq`), so the
 * rule is derived from stored tickets and needs no extra column.
 */
export const FREE_TICKET_EVERY = 10;

/** How many of `ordered` new tickets are free for a member who holds `owned`. */
export function freeTicketsInOrder(owned: number, ordered: number): number {
  return Math.floor((owned + ordered) / FREE_TICKET_EVERY) - Math.floor(owned / FREE_TICKET_EVERY);
}

/** True for the member's 10th, 20th, ... ticket on a lot (1-based position). */
export function isFreePosition(position: number): boolean {
  return position > 0 && position % FREE_TICKET_EVERY === 0;
}
