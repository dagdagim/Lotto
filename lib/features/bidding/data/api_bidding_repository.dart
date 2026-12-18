import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/telegram/telegram_mini_app.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_errors.dart';
import '../../../core/utils/bid_amount.dart';
import '../../auctions/domain/models/auction.dart';
import '../domain/models/bid_entry.dart';
import '../domain/models/payment_intent.dart';
import 'bidding_repository.dart';
import 'pending_payment_store.dart';

/// Paid bids through `POST /auctions/:id/checkout-bid`. The server verifies
/// the payment, issues the ticket and records the bid in one transaction;
/// uniqueness is only known from its answer.
///
/// With live payments the server answers `status: awaiting_payment` and a
/// hosted `checkoutUrl` (Chapa / MeskelPay): the app opens that page, then
/// polls `GET /payments/intents/:id` until the server has verified the
/// payment with the provider and issued the tickets.
class ApiBiddingRepository implements BiddingRepository {
  ApiBiddingRepository(
    this._api, {
    this.pollInterval = const Duration(seconds: 3),
    this.paymentTimeout = const Duration(minutes: 15),
    Future<bool> Function(Uri url)? openPaymentPage,
    PendingPaymentStore? pendingPayments,
  }) : _openPaymentPage = openPaymentPage ?? _launchPaymentPage,
       _pending = pendingPayments;

  final ApiClient _api;
  final PendingPaymentStore? _pending;
  final Duration pollInterval;
  final Duration paymentTimeout;
  final Future<bool> Function(Uri url) _openPaymentPage;

  static Future<bool> _launchPaymentPage(Uri url) async {
    // Telegram's Mini App blocks new windows; it opens links itself.
    final telegram = TelegramMiniApp.instance;
    if (telegram.isActive) {
      telegram.openExternalLink(url.toString());
      return true;
    }
    return launchUrl(
      url,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  /// Tells the server where the provider should send the member back to:
  /// the app (Android/iOS) or the website.
  static const _client = kIsWeb ? 'web' : 'app';

  /// Returns the checkout answer once tickets exist: straight away for
  /// sandbox servers, after the member pays on the provider page otherwise.
  Future<Map<String, dynamic>> _completePayment(
    Map<String, dynamic> body,
    String auctionId,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  ) async {
    if (body['status'] != 'awaiting_payment') return body;
    final intentId = body['intentId'] as String;
    final checkoutUrl = Uri.parse(body['checkoutUrl'] as String);
    onPhaseChanged?.call(PaymentVerificationPhase.awaitingProviderConfirmation);
    final opened = await _openPaymentPage(checkoutUrl);
    if (!opened) {
      throw const PaymentFailure(
        message: "Couldn't open the payment page.",
        code: 'PAYMENT_PAGE_NOT_OPENED',
        recoveryHint: 'Tap Pay to try again. You have not been charged.',
      );
    }
    await _pending?.save(
      PendingPayment(intentId: intentId, auctionId: auctionId),
    );
    return _waitForPayment(intentId, onPhaseChanged);
  }

  /// Polls the server until it has verified the payment with the provider.
  /// Brief network drops (switching back from the browser) are retried.
  Future<Map<String, dynamic>> _waitForPayment(
    String intentId,
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  ) async {
    final deadline = DateTime.now().add(paymentTimeout);
    var first = true;
    while (DateTime.now().isBefore(deadline)) {
      if (!first) await Future<void>.delayed(pollInterval);
      first = false;
      final Map<String, dynamic> next;
      try {
        final res = await _api.get<Map<String, dynamic>>(
          '/payments/intents/$intentId',
        );
        next = res.data!;
      } on DioException catch (e) {
        if (e.response == null) continue;
        // The server answered with a final error (failed, refunded, ...).
        await _pending?.clear();
        rethrow;
      }
      if (next['status'] != 'awaiting_payment') {
        await _pending?.clear();
        onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
        return next;
      }
    }
    throw const PaymentFailure(
      message: 'Payment not confirmed yet.',
      code: 'PAYMENT_PENDING',
      recoveryHint:
          'If you already paid, tap Pay to check again; you will not be charged twice. Otherwise tap Pay to reopen the payment page.',
    );
  }

  BidBatchSubmissionResult _batchResult(Map<String, dynamic> body, String key) {
    final bids = (body['bids'] as List<dynamic>)
        .map((item) => bidFromJson(item as Map<String, dynamic>, _api))
        .toList();
    return BidBatchSubmissionResult(
      bids: bids,
      paymentReference: body['paymentReference'] as String? ?? '',
      receiptId: body['receiptId'] as String,
      totalPaidEtb: (body['totalPaidEtb'] as num).round(),
      idempotencyKey: body['idempotencyKey'] as String? ?? key,
      verifiedAt: DateTime.parse(body['verifiedAt'] as String).toLocal(),
      isDemoSimulated: false,
    );
  }

  @override
  Future<BidBatchSubmissionResult> resumeHostedPayment(
    String intentId, {
    void Function(PaymentVerificationPhase phase)? onPhaseChanged,
  }) async {
    onPhaseChanged?.call(PaymentVerificationPhase.awaitingProviderConfirmation);
    try {
      final body = await _waitForPayment(intentId, onPhaseChanged);
      final result = _batchResult(body, intentId);
      onPhaseChanged?.call(PaymentVerificationPhase.accepted);
      return result;
    } catch (error) {
      final failure = mapApiError(error);
      onPhaseChanged?.call(PaymentVerificationPhase.failed);
      throw failure;
    }
  }

  /// A single-ticket answer: the classic `bid` shape, or the batch shape the
  /// payment-status endpoint returns after a hosted payment.
  BidSubmissionResult _singleResult(Map<String, dynamic> body, String key) {
    final bidJson =
        (body['bid'] ?? (body['bids'] as List<dynamic>).first)
            as Map<String, dynamic>;
    return BidSubmissionResult(
      bidEntry: bidFromJson(bidJson, _api),
      paymentReference: body['paymentReference'] as String? ?? '',
      idempotencyKey: body['idempotencyKey'] as String? ?? key,
      verifiedAt: DateTime.parse(body['verifiedAt'] as String).toLocal(),
      isDemoSimulated: false,
    );
  }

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
          'client': _client,
        },
      );
      final body = await _completePayment(
        res.data!,
        auction.id,
        onPhaseChanged,
      );
      onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
      final result = _singleResult(body, idempotencyKey);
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
          'client': _client,
        },
      );
      final body = await _completePayment(
        res.data!,
        auction.id,
        onPhaseChanged,
      );
      onPhaseChanged?.call(PaymentVerificationPhase.verifyingServer);
      final result = _batchResult(body, idempotencyKey);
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
    isFree: j['isFree'] as bool? ?? false,
    winningAmount: switch (j['winningAmount']) {
      final String amount => BidAmount.parse(amount),
      _ => null,
    },
  );
}
