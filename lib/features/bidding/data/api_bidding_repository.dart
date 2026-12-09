import '../../../core/network/api_client.dart';
import '../../../core/network/api_errors.dart';
import '../../../core/utils/bid_amount.dart';
import '../../auctions/domain/models/auction.dart';
import '../domain/models/bid_entry.dart';
import '../domain/models/payment_intent.dart';
import 'bidding_repository.dart';

/// Paid bids through `POST /auctions/:id/checkout-bid`. The server verifies
/// the payment, issues the ticket and records the bid in one transaction;
/// uniqueness is only known from its answer.
class ApiBiddingRepository implements BiddingRepository {
  ApiBiddingRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<BidEntry>> fetchMyBids() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/bids/me');
    return res.data!
        .map((j) => bidFromJson(j as Map<String, dynamic>, _api))
        .toList();
  });

  @override
  Future<BidSubmissionResult> submitVerifiedBid({
    required Auction auction,
    required BidAmount amount,
    required PaymentProviderMethod paymentMethod,
    required String idempotencyKey,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  }) async {
    onPhaseChanged?.call(PaymentVerificationPhase.creatingIntent);
    try {
      onPhaseChanged?.call(
        PaymentVerificationPhase.awaitingProviderConfirmation,
      );
      final res = await _api.post<Map<String, dynamic>>(
        '/auctions/${auction.id}/checkout-bid',
        idempotencyKey: idempotencyKey,
        // Honoured only by sandbox servers, to rehearse failure paths.
        headers: switch (demoOutcome) {
          SimulatedPaymentOutcome.normalSuccess => null,
          SimulatedPaymentOutcome.providerDeclined => {
            'X-Sandbox-Outcome': 'declined',
          },
          SimulatedPaymentOutcome.reconciliationNeeded => {
            'X-Sandbox-Outcome': 'reconciliation',
          },
        },
        data: {
          'bidAmount': amount.toApiDecimal(),
          'paymentMethod': paymentMethod.name,
        },
      );
      onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
      final body = res.data!;
      final result = BidSubmissionResult(
        bidEntry: bidFromJson(body['bid'] as Map<String, dynamic>, _api),
        paymentReference: body['paymentReference'] as String? ?? '',
        idempotencyKey: body['idempotencyKey'] as String? ?? idempotencyKey,
        verifiedAt: DateTime.parse(body['verifiedAt'] as String).toLocal(),
        isDemoSimulated: false,
      );
      onPhaseChanged?.call(PaymentVerificationPhase.accepted);
      return result;
    } catch (error) {
      final failure = mapApiError(error);
      onPhaseChanged?.call(PaymentVerificationPhase.failed);
      throw failure;
    }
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
    if (amounts.length == 1) {
      final result = await submitVerifiedBid(
        auction: auction,
        amount: amounts.single,
        paymentMethod: paymentMethod,
        idempotencyKey: idempotencyKey,
        demoOutcome: demoOutcome,
        onPhaseChanged: onPhaseChanged,
      );
      return BidBatchSubmissionResult.fromSingle(result);
    }

    onPhaseChanged?.call(PaymentVerificationPhase.creatingIntent);
    try {
      onPhaseChanged?.call(
        PaymentVerificationPhase.awaitingProviderConfirmation,
      );
      final res = await _api.post<Map<String, dynamic>>(
        '/auctions/${auction.id}/checkout-bids',
        idempotencyKey: idempotencyKey,
        headers: switch (demoOutcome) {
          SimulatedPaymentOutcome.normalSuccess => null,
          SimulatedPaymentOutcome.providerDeclined => {
            'X-Sandbox-Outcome': 'declined',
          },
          SimulatedPaymentOutcome.reconciliationNeeded => {
            'X-Sandbox-Outcome': 'reconciliation',
          },
        },
        data: {
          'bidAmounts': amounts.map((amount) => amount.toApiDecimal()).toList(),
          'paymentMethod': paymentMethod.name,
        },
      );
      onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
      final body = res.data!;
      final bids = (body['bids'] as List<dynamic>)
          .map((item) => bidFromJson(item as Map<String, dynamic>, _api))
          .toList();
      final result = BidBatchSubmissionResult(
        bids: bids,
        paymentReference: body['paymentReference'] as String? ?? '',
        receiptId: body['receiptId'] as String,
        totalPaidEtb: (body['totalPaidEtb'] as num).round(),
        idempotencyKey: body['idempotencyKey'] as String? ?? idempotencyKey,
        verifiedAt: DateTime.parse(body['verifiedAt'] as String).toLocal(),
        isDemoSimulated: false,
      );
      onPhaseChanged?.call(PaymentVerificationPhase.accepted);
      return result;
    } catch (error) {
      final failure = mapApiError(error);
      onPhaseChanged?.call(PaymentVerificationPhase.failed);
      throw failure;
    }
  }

  /// Competitors are real people on a live server; nothing to simulate.
  @override
  Future<BidEntry?> simulateCompetitorDuplicate(String bidId) {
    throw UnsupportedError('Only available in demo mode.');
  }
}

const _bidStatuses = {
  'CURRENTLY_UNIQUE': BidStatus.currentlyUnique,
  'DUPLICATE': BidStatus.duplicate,
  'WON': BidStatus.won,
  'NOT_WON': BidStatus.notWon,
  'CLOSED_NO_WINNER': BidStatus.closedNoWinner,
};

BidEntry bidFromJson(Map<String, dynamic> j, ApiClient api) {
  final updated = j['statusUpdatedAt'] as String?;
  return BidEntry(
    id: j['id'] as String,
    auctionId: j['auctionId'] as String,
    auctionTitle: j['auctionTitle'] as String,
    auctionImage: api.resolveMedia(j['auctionImage'] as String? ?? ''),
    ticketReference: j['ticketReference'] as String,
    receiptId: j['receiptId'] as String,
    amount: BidAmount.parse(j['amount'] as String),
    ticketPriceEtb: (j['ticketPriceEtb'] as num).toInt(),
    status: _bidStatuses[j['status']] ?? BidStatus.closedNoWinner,
    submittedAt: DateTime.parse(j['submittedAt'] as String).toLocal(),
    auctionClosesAt: DateTime.parse(j['auctionClosesAt'] as String).toLocal(),
    wasPreviouslyUnique: j['wasPreviouslyUnique'] as bool? ?? false,
    statusUpdatedAt: updated == null ? null : DateTime.parse(updated).toLocal(),
    paymentMethodLabel: j['paymentMethodLabel'] as String? ?? '',
  );
}
