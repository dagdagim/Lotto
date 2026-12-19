import '../../../core/constants/auction_rules.dart';
import '../../../core/constants/free_ticket_rule.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/utils/bid_amount.dart';
import '../../auctions/data/auction_repository.dart';
import '../../auctions/domain/models/auction.dart';
import '../../notifications/data/notifications_repository.dart';
import '../../notifications/domain/models/app_notification.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/models/payment_receipt.dart';
import '../domain/models/bid_entry.dart';
import '../domain/models/payment_intent.dart';

enum SimulatedPaymentOutcome {
  normalSuccess,
  providerDeclined,
  reconciliationNeeded,
}

abstract interface class BiddingRepository {
  Future<List<BidEntry>> fetchMyBids();

  /// Submits a ticket payment and bid atomically to the backend.
  ///
  /// Returns bid uniqueness status (`CURRENTLY UNIQUE` or `DUPLICATE`) ONLY
  /// after server-side payment verification and ticket issuance succeed.
  Future<BidSubmissionResult> submitVerifiedBid({
    required Auction auction,
    required BidAmount amount,
    required PaymentProviderMethod paymentMethod,
    required String idempotencyKey,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  });

  /// Charges once for the order and issues one ticket for each unique amount.
  Future<BidBatchSubmissionResult> submitVerifiedBids({
    required Auction auction,
    required List<BidAmount> amounts,
    required PaymentProviderMethod paymentMethod,
    required String idempotencyKey,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  });

  /// Waits for a hosted (Chapa) payment the member left the app to finish,
  /// e.g. after Android closed the app while the payment page was open.
  Future<BidBatchSubmissionResult> resumeHostedPayment(
    String intentId, {
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  });

  /// Simulates an external participant submitting the same bid amount on an
  /// active auction, transitioning the user's `CURRENTLY UNIQUE` bid into
  /// `DUPLICATE` and triggering a notification.
  Future<BidEntry?> simulateCompetitorDuplicate(String bidId);
}

class DemoBiddingRepository implements BiddingRepository {
  DemoBiddingRepository({
    required DemoAuctionRepository auctionRepository,
    required DemoNotificationsRepository notificationsRepository,
    required DemoProfileRepository profileRepository,
  }) : _auctionRepository = auctionRepository,
       _notificationsRepository = notificationsRepository,
       _profileRepository = profileRepository {
    _seedInitialState();
  }

  final DemoAuctionRepository _auctionRepository;
  final DemoNotificationsRepository _notificationsRepository;
  final DemoProfileRepository _profileRepository;

  final List<BidEntry> _userBids = [];
  final Map<String, BidBatchSubmissionResult> _idempotentResults = {};

  /// Private backend-only bid frequency ledger.
  /// NEVER exposed through any repository method to the UI.
  final Map<String, Map<int, int>> _privateServerFrequencies = {};

  void _seedInitialState() {
    final now = DateTime.now();

    // Private simulated market bids (never exposed prior to submission).
    _privateServerFrequencies['auc_macbook_m3'] = {
      1: 14, // 0.01
      2: 9, // 0.02
      5: 6, // 0.05
      10: 5, // 0.10
      15: 3, // 0.15
      25: 4, // 0.25
      135: 1, // 1.35 (matches user's active unique seed)
      240: 2, // 2.40 (matches user's duplicate seed)
    };
    _privateServerFrequencies['auc_byd_dolphin'] = {
      1: 22,
      2: 18,
      3: 11,
      50: 4,
      100: 7,
      412: 1, // 4.12
    };
    _privateServerFrequencies['auc_iphone_16_pm'] = {
      1: 19,
      2: 12,
      10: 5,
      88: 2,
      240: 2,
    };
    _privateServerFrequencies['auc_ps5_slim'] = {1: 7, 15: 2};

    _userBids.addAll([
      BidEntry(
        id: 'bid_seed_1',
        auctionId: 'auc_macbook_m3',
        auctionTitle: 'MacBook Air 15" M3 (Midnight)',
        auctionImage: 'assets/images/products/macbook_air_m3.jpg',
        ticketReference: 'GB-TKT-89241',
        receiptId: 'RCP-2026-88412',
        amount: BidAmount.parse('1.35'),
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        status: BidStatus.currentlyUnique,
        submittedAt: now.subtract(const Duration(hours: 3)),
        auctionClosesAt: now.add(const Duration(hours: 4, minutes: 38)),
        paymentMethodLabel: 'Telebirr',
      ),
      BidEntry(
        id: 'bid_seed_2',
        auctionId: 'auc_iphone_16_pm',
        auctionTitle: 'iPhone 16 Pro Max 256GB',
        auctionImage: 'assets/images/products/iphone_16_pro_max.jpg',
        ticketReference: 'GB-TKT-89105',
        receiptId: 'RCP-2026-88290',
        amount: BidAmount.parse('2.40'),
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        status: BidStatus.duplicate,
        submittedAt: now.subtract(const Duration(hours: 6)),
        auctionClosesAt: now.add(const Duration(hours: 2, minutes: 14)),
        wasPreviouslyUnique: true,
        statusUpdatedAt: now.subtract(const Duration(minutes: 42)),
        paymentMethodLabel: 'CBE Birr',
      ),
      BidEntry(
        id: 'bid_seed_3',
        auctionId: 'auc_watch_closed',
        auctionTitle: 'Tissot Heritage Gold Chronograph',
        auctionImage: 'assets/images/products/chronograph_watch.jpg',
        ticketReference: 'GB-TKT-87410',
        receiptId: 'RCP-2026-86904',
        amount: BidAmount.parse('0.84'),
        ticketPriceEtb: AuctionRules.ticketPriceEtb,
        status: BidStatus.notWon,
        submittedAt: now.subtract(const Duration(days: 2)),
        auctionClosesAt: now.subtract(const Duration(days: 1)),
        paymentMethodLabel: 'Chapa Instant Pay',
        winningAmount: BidAmount.parse('0.37'),
      ),
    ]);
  }

  @override
  Future<List<BidEntry>> fetchMyBids() async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    return List<BidEntry>.unmodifiable(_userBids);
  }

  @override
  Future<BidSubmissionResult> submitVerifiedBid({
    required Auction auction,
    required BidAmount amount,
    required PaymentProviderMethod paymentMethod,
    required String idempotencyKey,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  }) async {
    final batch = await submitVerifiedBids(
      auction: auction,
      amounts: [amount],
      paymentMethod: paymentMethod,
      idempotencyKey: idempotencyKey,
      demoOutcome: demoOutcome,
      onPhaseChanged: onPhaseChanged,
    );
    return BidSubmissionResult(
      bidEntry: batch.bids.single,
      paymentReference: batch.paymentReference,
      idempotencyKey: batch.idempotencyKey,
      verifiedAt: batch.verifiedAt,
      isDemoSimulated: batch.isDemoSimulated,
    );
  }

  @override
  Future<BidBatchSubmissionResult> submitVerifiedBids({
    required Auction auction,
    required List<BidAmount> amounts,
    required PaymentProviderMethod paymentMethod,
    required String idempotencyKey,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  }) async {
    final cached = _idempotentResults[idempotencyKey];
    if (cached != null) {
      onPhaseChanged?.call(PaymentVerificationPhase.accepted);
      return cached;
    }
    if (amounts.isEmpty || amounts.length > 10) {
      throw const ValidationFailure(
        message: 'Choose between 1 and 10 tickets.',
        code: 'INVALID_TICKET_COUNT',
      );
    }
    if (amounts.toSet().length != amounts.length) {
      throw const ValidationFailure(
        message: 'Each ticket must use a different bid amount.',
        code: 'DUPLICATE_BID_AMOUNTS',
      );
    }
    if (!auction.isAcceptingBids) throw const AuctionClosedFailure();

    final alreadyPicked = _userBids
        .where((bid) => bid.auctionId == auction.id)
        .map((bid) => bid.amount)
        .toSet();
    final conflict = amounts.where(alreadyPicked.contains).firstOrNull;
    if (conflict != null) {
      throw ValidationFailure(
        message:
            'You already picked ${conflict.formatted} ETB for this prize. Choose a different number.',
        code: 'AMOUNT_ALREADY_PICKED',
        recoveryHint: 'You were not charged.',
      );
    }

    // Every 10th ticket on a prize is free (same rule as the server).
    final owned = _userBids.where((b) => b.auctionId == auction.id).length;
    final freeCount = freeTicketsInOrder(owned, amounts.length);
    final totalEtb = auction.ticketPriceEtb * (amounts.length - freeCount);

    onPhaseChanged?.call(PaymentVerificationPhase.creatingIntent);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    onPhaseChanged?.call(PaymentVerificationPhase.awaitingProviderConfirmation);
    await Future<void>.delayed(const Duration(milliseconds: 350));

    if (demoOutcome == SimulatedPaymentOutcome.providerDeclined &&
        totalEtb > 0) {
      onPhaseChanged?.call(PaymentVerificationPhase.failed);
      throw PaymentFailure(
        message:
            '${paymentMethod.title} did not confirm the $totalEtb ETB payment request.',
        code: 'PROVIDER_DECLINED',
        recoveryHint:
            'No tickets were issued and no charge occurred. Check your balance or try another method.',
      );
    }

    onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (demoOutcome == SimulatedPaymentOutcome.reconciliationNeeded) {
      onPhaseChanged?.call(PaymentVerificationPhase.reconciling);
      await Future<void>.delayed(const Duration(milliseconds: 360));
      onPhaseChanged?.call(PaymentVerificationPhase.failed);
      throw const PaymentFailure(
        message:
            'Payment confirmation reached reconciliation queue while securing your tickets.',
        code: 'RECONCILIATION_PENDING',
        recoveryHint:
            'Tap Retry Verification using the same idempotent transaction — you will NOT be charged twice.',
        needsReconciliation: true,
      );
    }

    final freqMap = _privateServerFrequencies.putIfAbsent(
      auction.id,
      () => <int, int>{},
    );
    final statuses = <BidStatus>[];
    for (final amount in amounts) {
      final updatedCount = (freqMap[amount.minorUnits] ?? 0) + 1;
      freqMap[amount.minorUnits] = updatedCount;
      statuses.add(
        updatedCount == 1 ? BidStatus.currentlyUnique : BidStatus.duplicate,
      );

      if (updatedCount > 1) {
        for (var i = 0; i < _userBids.length; i++) {
          final existing = _userBids[i];
          if (existing.auctionId == auction.id &&
              existing.amount == amount &&
              existing.status == BidStatus.currentlyUnique) {
            _userBids[i] = existing.copyWith(
              status: BidStatus.duplicate,
              wasPreviouslyUnique: true,
              statusUpdatedAt: DateTime.now(),
            );
          }
        }
      }
    }

    final now = DateTime.now();
    final seq = 90000 + _userBids.length * 13 + (now.millisecond % 97);
    final receiptId = 'RCP-2026-$seq';
    final paymentRef = '${paymentMethod.name.toUpperCase()}-$seq';
    final ticketReferences = List.generate(
      amounts.length,
      (index) => 'GB-TKT-${seq + index}',
    );
    final entries = List.generate(
      amounts.length,
      (index) => BidEntry(
        id: 'bid_${now.microsecondsSinceEpoch}_$index',
        auctionId: auction.id,
        auctionTitle: auction.title,
        auctionImage: auction.primaryImage,
        ticketReference: ticketReferences[index],
        receiptId: receiptId,
        amount: amounts[index],
        ticketPriceEtb: isFreeTicketPosition(owned + index + 1)
            ? 0
            : auction.ticketPriceEtb,
        status: statuses[index],
        submittedAt: now,
        auctionClosesAt: auction.closesAt,
        paymentMethodLabel: paymentMethod.title,
        isFree: isFreeTicketPosition(owned + index + 1),
      ),
    );

    _userBids.insertAll(0, entries.reversed);
    for (var i = 0; i < amounts.length; i++) {
      _auctionRepository.incrementTicketCount(auction.id);
    }
    _profileRepository.addReceipt(
      PaymentReceipt(
        receiptId: receiptId,
        providerReference: paymentRef,
        ticketReference: ticketReferences.first,
        ticketReferences: ticketReferences,
        auctionId: auction.id,
        auctionTitle: auction.title,
        amountPaidEtb: totalEtb,
        paymentMethod: paymentMethod.title,
        status: ReceiptStatus.verified,
        issuedAt: now,
      ),
    );
    _notificationsRepository.pushNotification(
      AppNotification(
        id: 'notif_pay_${now.microsecondsSinceEpoch}',
        type: AppNotificationType.paymentSuccess,
        title: totalEtb == 0
            ? 'Free Ticket Issued'
            : '$totalEtb ETB Payment Verified',
        body: totalEtb == 0
            ? 'Every ${kFreeTicketEvery}th ticket on ${auction.title} is on us.'
            : 'Receipt $receiptId via ${paymentMethod.title} confirmed. ${amounts.length} tickets issued for ${auction.title}.'
                  '${freeCount > 0 ? ' $freeCount free.' : ''}',
        createdAt: now,
        auctionId: auction.id,
        ticketReference: ticketReferences.first,
      ),
    );
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      _notificationsRepository.pushNotification(
        AppNotification(
          id: 'notif_bid_${now.microsecondsSinceEpoch}_$i',
          type: AppNotificationType.bidAccepted,
          title: 'Bid Accepted: ${entry.amount.formattedWithCurrency}',
          body:
              'Ticket ${entry.ticketReference} is ${entry.status.badgeLabel}. Status may change until auction closes.',
          createdAt: now,
          auctionId: auction.id,
          ticketReference: entry.ticketReference,
        ),
      );
    }

    final result = BidBatchSubmissionResult(
      bids: entries,
      paymentReference: paymentRef,
      receiptId: receiptId,
      totalPaidEtb: totalEtb,
      idempotencyKey: idempotencyKey,
      verifiedAt: now,
      isDemoSimulated: true,
    );
    _idempotentResults[idempotencyKey] = result;
    onPhaseChanged?.call(PaymentVerificationPhase.accepted);
    return result;
  }

  /// Demo payments settle instantly; there is never one to pick back up.
  @override
  Future<BidBatchSubmissionResult> resumeHostedPayment(
    String intentId, {
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  }) {
    throw const PaymentFailure(
      message: 'No payment in progress.',
      code: 'PAYMENT_NOT_FOUND',
    );
  }

  @override
  Future<BidEntry?> simulateCompetitorDuplicate(String bidId) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final index = _userBids.indexWhere((b) => b.id == bidId);
    if (index == -1) return null;

    final target = _userBids[index];
    if (target.status != BidStatus.currentlyUnique) {
      return target;
    }

    final freqMap = _privateServerFrequencies.putIfAbsent(
      target.auctionId,
      () => <int, int>{},
    );
    freqMap[target.amount.minorUnits] =
        (freqMap[target.amount.minorUnits] ?? 1) + 1;

    final now = DateTime.now();
    final updated = target.copyWith(
      status: BidStatus.duplicate,
      wasPreviouslyUnique: true,
      statusUpdatedAt: now,
    );
    _userBids[index] = updated;

    _notificationsRepository.pushNotification(
      AppNotification(
        id: 'notif_dup_${now.microsecondsSinceEpoch}',
        type: AppNotificationType.bidStatusChanged,
        title: 'Bid Status Changed to Duplicate',
        body:
            'Another participant submitted ${target.amount.formattedWithCurrency} on ${target.auctionTitle}. Ticket ${target.ticketReference} is now DUPLICATE.',
        createdAt: now,
        auctionId: target.auctionId,
        ticketReference: target.ticketReference,
      ),
    );

    return updated;
  }
}
