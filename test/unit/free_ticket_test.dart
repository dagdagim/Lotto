import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/constants/free_ticket_rule.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/features/auctions/data/auction_repository.dart';
import 'package:nati_lotto/features/bidding/data/bidding_repository.dart';
import 'package:nati_lotto/features/bidding/domain/models/payment_intent.dart';
import 'package:nati_lotto/features/notifications/data/notifications_repository.dart';
import 'package:nati_lotto/features/profile/data/profile_repository.dart';

void main() {
  test('every 10th ticket is free and the count starts again', () {
    expect(
      [for (var p = 1; p <= 30; p++) p].where(isFreeTicketPosition).toList(),
      [10, 20, 30],
    );
    expect(freeTicketsInOrder(0, 9), 0);
    expect(freeTicketsInOrder(9, 1), 1);
    expect(freeTicketsInOrder(7, 5), 1);
    expect(freeTicketsInOrder(10, 9), 0);
    expect(freeTicketsInOrder(19, 1), 1);
  });

  test('demo checkout charges for 9 tickets and gives the 10th free', () async {
    final auctions = DemoAuctionRepository();
    final repo = DemoBiddingRepository(
      auctionRepository: auctions,
      notificationsRepository: DemoNotificationsRepository(),
      profileRepository: DemoProfileRepository(),
    );
    final live = (await auctions.fetchAuctions()).firstWhere(
      (a) => a.isAcceptingBids,
    );
    final held = (await repo.fetchMyBids())
        .where((b) => b.auctionId == live.id)
        .length;
    final toNine = 9 - held % 10;

    // Fill up to the 9th ticket (in batches of at most 10).
    var remaining = toNine;
    var next = 6000;
    var batch = 0;
    while (remaining > 0) {
      final n = remaining > 10 ? 10 : remaining;
      final amounts = [
        for (var i = 0; i < n; i++) BidAmount.fromMinorUnits(next++),
      ];
      final paid = await repo.submitVerifiedBids(
        auction: live,
        amounts: amounts,
        paymentMethod: PaymentProviderMethod.chapa,
        idempotencyKey: 'free_fill_${batch++}',
      );
      expect(paid.totalPaidEtb, live.ticketPriceEtb * n);
      expect(paid.bids.any((b) => b.isFree), isFalse);
      remaining -= n;
    }

    final free = await repo.submitVerifiedBids(
      auction: live,
      amounts: [BidAmount.fromMinorUnits(next)],
      paymentMethod: PaymentProviderMethod.chapa,
      idempotencyKey: 'free_tenth',
    );
    expect(free.totalPaidEtb, 0);
    expect(free.bids.single.isFree, isTrue);
    expect(free.bids.single.ticketPriceEtb, 0);
  });
}
