/// Every 10th ticket a member holds on a prize is free (10th, 20th, 30th ...).
/// Mirrors backend/src/bidding/loyalty.ts; the server decides the real price.
const kFreeTicketEvery = 10;

/// How many of [ordered] new tickets are free for a member who holds [owned].
int freeTicketsInOrder(int owned, int ordered) =>
    (owned + ordered) ~/ kFreeTicketEvery - owned ~/ kFreeTicketEvery;

/// True for the member's 10th, 20th, ... ticket on a prize (1-based).
bool isFreeTicketPosition(int position) =>
    position > 0 && position % kFreeTicketEvery == 0;
