import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/errors/app_failure.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/features/auctions/data/auction_repository.dart';
import 'package:nati_lotto/features/auctions/domain/models/auction.dart';
import 'package:nati_lotto/features/bidding/data/bidding_repository.dart';
import 'package:nati_lotto/features/bidding/domain/models/bid_entry.dart';
import 'package:nati_lotto/features/bidding/domain/models/payment_intent.dart';
import 'package:nati_lotto/features/notifications/data/notifications_repository.dart';
import 'package:nati_lotto/features/profile/data/profile_repository.dart';

void main() {
  late DemoAuctionRepository auctionRepo;
  late DemoNotificationsRepository notifRepo;
  late DemoProfileRepository profileRepo;
  late DemoBiddingRepository biddingRepo;

  setUp(() {
    auctionRepo = DemoAuctionRepository();
    notifRepo = DemoNotificationsRepository();
    profileRepo = DemoProfileRepository();
    biddingRepo = DemoBiddingRepository(
      auctionRepository: auctionRepo,
      notificationsRepository: notifRepo,
      profileRepository: profileRepo,
    );
  });

  test(
    'post-acceptance reveals CURRENTLY UNIQUE or DUPLICATE and enforces idempotency',
    () async {
      final auctions = await auctionRepo.fetchAuctions();
      final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');

      // 7.77 is untouched in seed private frequencies -> CURRENTLY UNIQUE.
      final uniqueResult = await biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('7.77'),
        paymentMethod: PaymentProviderMethod.telebirr,
        idempotencyKey: 'idem_test_unique_777',
      );
      expect(uniqueResult.bidEntry.status, BidStatus.currentlyUnique);
      expect(uniqueResult.bidEntry.ticketPriceEtb, 50);

      // Repeating with the SAME idempotency key returns exact same ticket without double charge.
      final replayedResult = await biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('7.77'),
        paymentMethod: PaymentProviderMethod.telebirr,
        idempotencyKey: 'idem_test_unique_777',
      );
      expect(
        replayedResult.bidEntry.ticketReference,
        uniqueResult.bidEntry.ticketReference,
      );

      // 0.01 is already populated in server ledger -> DUPLICATE after payment.
      final duplicateResult = await biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('0.01'),
        paymentMethod: PaymentProviderMethod.cbeBirr,
        idempotencyKey: 'idem_test_dup_001',
      );
      expect(duplicateResult.bidEntry.status, BidStatus.duplicate);
    },
  );

  test('multiple tickets share one charge and are issued together', () async {
    final auctions = await auctionRepo.fetchAuctions();
    final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');
    final amounts = [BidAmount.parse('7.77'), BidAmount.parse('8.88')];

    final result = await biddingRepo.submitVerifiedBids(
      auction: macbook,
      amounts: amounts,
      paymentMethod: PaymentProviderMethod.telebirr,
      idempotencyKey: 'idem_batch_777_888',
    );

    expect(result.bids, hasLength(2));
    expect(result.bids.map((bid) => bid.amount).toList(), amounts);
    expect(result.bids.map((bid) => bid.ticketReference).toSet(), hasLength(2));
    expect(result.bids.map((bid) => bid.receiptId).toSet(), {result.receiptId});
    expect(result.totalPaidEtb, 100);

    final receipts = await profileRepo.fetchPaymentHistory();
    final receipt = receipts.singleWhere(
      (r) => r.receiptId == result.receiptId,
    );
    expect(receipt.amountPaidEtb, 100);
    expect(receipt.ticketReferences, hasLength(2));

    final replay = await biddingRepo.submitVerifiedBids(
      auction: macbook,
      amounts: amounts,
      paymentMethod: PaymentProviderMethod.telebirr,
      idempotencyKey: 'idem_batch_777_888',
    );
    expect(
      replay.bids.map((bid) => bid.ticketReference).toList(),
      result.bids.map((bid) => bid.ticketReference).toList(),
    );
    expect(
      (await profileRepo.fetchPaymentHistory()).where(
        (r) => r.receiptId == result.receiptId,
      ),
      hasLength(1),
    );
  });

  test(
    'competitor duplicate transitions CURRENTLY UNIQUE to DUPLICATE and notifies user',
    () async {
      final auctions = await auctionRepo.fetchAuctions();
      final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');

      final result = await biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('99.99'),
        paymentMethod: PaymentProviderMethod.chapa,
        idempotencyKey: 'idem_test_9999',
      );
      expect(result.bidEntry.status, BidStatus.currentlyUnique);

      final updated = await biddingRepo.simulateCompetitorDuplicate(
        result.bidEntry.id,
      );
      expect(updated, isNotNull);
      expect(updated!.status, BidStatus.duplicate);
      expect(updated.wasPreviouslyUnique, isTrue);

      final notifs = await notifRepo.fetchNotifications();
      expect(
        notifs.any((n) => n.ticketReference == result.bidEntry.ticketReference),
        isTrue,
      );
    },
  );

  test(
    'reconciliation failure can safely recover on retry with same idempotency key',
    () async {
      final auctions = await auctionRepo.fetchAuctions();
      final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');

      await expectLater(
        () => biddingRepo.submitVerifiedBid(
          auction: macbook,
          amount: BidAmount.parse('12.34'),
          paymentMethod: PaymentProviderMethod.telebirr,
          idempotencyKey: 'idem_reconcile_1234',
          demoOutcome: SimulatedPaymentOutcome.reconciliationNeeded,
        ),
        throwsA(anything),
      );

      final receiptsBefore = await profileRepo.fetchPaymentHistory();
      expect(
        receiptsBefore.any(
          (r) => r.auctionId == macbook.id && r.receiptId.contains('1234'),
        ),
        isFalse,
      );

      final recovered = await biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('12.34'),
        paymentMethod: PaymentProviderMethod.telebirr,
        idempotencyKey: 'idem_reconcile_1234',
        demoOutcome: SimulatedPaymentOutcome.normalSuccess,
      );
      expect(recovered.bidEntry.amount, BidAmount.parse('12.34'));
    },
  );

  test(
    'flash auctions activate for <=2 days remaining or short admin flash',
    () async {
      final auctions = await auctionRepo.fetchAuctions();
      final tangSuv = auctions.firstWhere((a) => a.id == 'auc_tang_ev_suv');
      final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');
      final iphone = auctions.firstWhere((a) => a.id == 'auc_iphone_16_pm');

      expect(tangSuv.isSuper, isTrue);
      expect(macbook.isSuper, isFalse);
      expect(macbook.isFlash, isTrue);
      expect(iphone.isFlash, isTrue);
      expect(iphone.isAdminFlash, isTrue);
      expect(tangSuv.isFlash, isFalse);

      final flashed = await auctionRepo.setAdminFlash(
        auctionId: tangSuv.id,
        enabled: true,
        duration: const Duration(minutes: 45),
      );
      expect(flashed, isNotNull);
      expect(flashed!.isAdminFlash, isTrue);
      expect(flashed.isFlash, isTrue);
      expect(flashed.remainingTime.inMinutes, lessThanOrEqualTo(46));

      final restored = await auctionRepo.setAdminFlash(
        auctionId: tangSuv.id,
        enabled: false,
      );
      expect(restored!.isAdminFlash, isFalse);
      expect(restored.isFlash, isFalse);
    },
  );

  test(
    'only one Super Bid runs at a time; the next opens when it finishes',
    () async {
      var now = DateTime(2026, 12, 8, 9);
      final repo = DemoAuctionRepository(clock: () => now);

      var auctions = await repo.fetchAuctions();
      final liveSupers = auctions
          .where((a) => a.isSuper && a.status == AuctionStatus.live)
          .toList();
      expect(liveSupers.map((a) => a.id), ['auc_tang_ev_suv']);
      expect(auctions.any((a) => a.id == 'auc_byd_dolphin'), isFalse);

      // The Tang Super Bid finishes -> it completes and the Dolphin is added.
      now = liveSupers.single.closesAt.add(const Duration(seconds: 1));
      auctions = await repo.fetchAuctions();

      final tang = auctions.firstWhere((a) => a.id == 'auc_tang_ev_suv');
      expect(tang.status, AuctionStatus.completed);

      final dolphin = auctions.firstWhere((a) => a.id == 'auc_byd_dolphin');
      expect(dolphin.status, AuctionStatus.live);
      expect(dolphin.opensAt, now);
      expect(dolphin.closesAt, now.add(const Duration(days: 3)));
      expect(
        auctions.where((a) => a.isSuper && a.status == AuctionStatus.live),
        hasLength(1),
      );
    },
  );

  test('a member cannot pick the same number twice on one prize', () async {
    final auctions = await auctionRepo.fetchAuctions();
    final macbook = auctions.firstWhere((a) => a.id == 'auc_macbook_m3');
    final iphone = auctions.firstWhere((a) => a.id == 'auc_iphone_16_pm');

    await biddingRepo.submitVerifiedBid(
      auction: macbook,
      amount: BidAmount.parse('4.44'),
      paymentMethod: PaymentProviderMethod.telebirr,
      idempotencyKey: 'pick_once_1',
    );

    await expectLater(
      biddingRepo.submitVerifiedBid(
        auction: macbook,
        amount: BidAmount.parse('4.44'),
        paymentMethod: PaymentProviderMethod.chapa,
        idempotencyKey: 'pick_once_2',
      ),
      throwsA(
        isA<ValidationFailure>()
            .having((f) => f.code, 'code', 'AMOUNT_ALREADY_PICKED')
            .having((f) => f.message, 'message', contains('already picked')),
      ),
    );

    // The same number is fine on another prize, and another number here.
    await biddingRepo.submitVerifiedBid(
      auction: iphone,
      amount: BidAmount.parse('4.44'),
      paymentMethod: PaymentProviderMethod.telebirr,
      idempotencyKey: 'pick_once_3',
    );
    await biddingRepo.submitVerifiedBid(
      auction: macbook,
      amount: BidAmount.parse('4.45'),
      paymentMethod: PaymentProviderMethod.telebirr,
      idempotencyKey: 'pick_once_4',
    );
  });
}
