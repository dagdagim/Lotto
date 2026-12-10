import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/errors/app_failure.dart';
import 'package:nati_lotto/core/network/api_client.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/features/auctions/data/auction_repository.dart';
import 'package:nati_lotto/features/auctions/domain/models/auction.dart';
import 'package:nati_lotto/features/bidding/data/api_bidding_repository.dart';
import 'package:nati_lotto/features/bidding/data/pending_payment_store.dart';
import 'package:nati_lotto/features/bidding/domain/models/payment_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers each request with the next canned body for its path.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.script);

  final Map<String, List<Map<String, dynamic>>> script;
  final List<String> calls = [];
  final Map<String, Object?> sent = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add('${options.method} ${options.path}');
    sent[options.path] = options.data;
    final queue = script[options.path]!;
    final body = queue.length > 1 ? queue.removeAt(0) : queue.first;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _config = AppConfig(
  apiBaseUrl: 'https://api.test/v1',
  supabaseUrl: '',
  supabaseAnonKey: '',
  useDemoData: false,
  environmentName: 'test',
);

Map<String, dynamic> _bidJson() => {
  'id': 'bid_1',
  'auctionId': 'auc_1',
  'auctionTitle': 'Smart Watch',
  'auctionImage': '',
  'ticketReference': 'NL-TKT-1',
  'receiptId': 'RCP-1',
  'amount': '4.56',
  'ticketPriceEtb': 20,
  'status': 'CURRENTLY_UNIQUE',
  'submittedAt': '2026-12-10T10:00:00Z',
  'auctionClosesAt': '2026-12-17T15:00:00Z',
  'paymentMethodLabel': 'Telebirr',
};

void main() {
  late Auction auction;
  setUpAll(() async {
    auction = (await DemoAuctionRepository().fetchAuctions()).first;
  });
  String checkoutPath() => '/auctions/${auction.id}/checkout-bid';

  test(
    'opens the hosted checkout, polls until paid, then returns the ticket',
    () async {
      final adapter = _ScriptedAdapter({
        checkoutPath(): [
          {
            'status': 'awaiting_payment',
            'intentId': 'pay_1',
            'checkoutUrl': 'https://checkout.chapa.co/pay/1',
          },
        ],
        '/payments/intents/pay_1': [
          {'status': 'awaiting_payment', 'intentId': 'pay_1'},
          {
            'bids': [_bidJson()],
            'paymentReference': 'APqDvYw1okk2',
            'receiptId': 'RCP-1',
            'totalPaidEtb': 20,
            'idempotencyKey': 'idem_1',
            'verifiedAt': '2026-12-10T10:01:00Z',
          },
        ],
      });
      final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
        ..httpClientAdapter = adapter;
      final opened = <Uri>[];
      final repo = ApiBiddingRepository(
        ApiClient(config: _config, dio: dio),
        pollInterval: Duration.zero,
        openPaymentPage: (url) async {
          opened.add(url);
          return true;
        },
      );
      final phases = <PaymentVerificationPhase>[];

      final result = await repo.submitVerifiedBid(
        auction: auction,
        amount: BidAmount.parse('4.56'),
        paymentMethod: PaymentProviderMethod.telebirr,
        idempotencyKey: 'idem_1',
        onPhaseChanged: phases.add,
      );

      expect(opened.single.toString(), 'https://checkout.chapa.co/pay/1');
      expect(
        adapter.calls.where((c) => c == 'GET /payments/intents/pay_1').length,
        2,
      );
      expect(result.bidEntry.ticketReference, 'NL-TKT-1');
      expect(result.paymentReference, 'APqDvYw1okk2');
      expect(
        phases,
        contains(PaymentVerificationPhase.awaitingProviderConfirmation),
      );
      expect(phases.last, PaymentVerificationPhase.accepted);
    },
  );

  test('gives up with a retryable failure when payment never lands', () async {
    final adapter = _ScriptedAdapter({
      checkoutPath(): [
        {
          'status': 'awaiting_payment',
          'intentId': 'pay_2',
          'checkoutUrl': 'https://checkout.chapa.co/pay/2',
        },
      ],
      '/payments/intents/pay_2': [
        {'status': 'awaiting_payment', 'intentId': 'pay_2'},
      ],
    });
    final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
      ..httpClientAdapter = adapter;
    final repo = ApiBiddingRepository(
      ApiClient(config: _config, dio: dio),
      pollInterval: const Duration(milliseconds: 1),
      paymentTimeout: const Duration(milliseconds: 20),
      openPaymentPage: (_) async => true,
    );

    await expectLater(
      repo.submitVerifiedBid(
        auction: auction,
        amount: BidAmount.parse('4.56'),
        paymentMethod: PaymentProviderMethod.telebirr,
        idempotencyKey: 'idem_2',
      ),
      throwsA(
        isA<PaymentFailure>().having((f) => f.code, 'code', 'PAYMENT_PENDING'),
      ),
    );
  });

  test('remembers the payment while the member is on Chapa', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PendingPaymentStore(await SharedPreferences.getInstance());
    PendingPayment? whileOnPage;
    final adapter = _ScriptedAdapter({
      checkoutPath(): [
        {
          'status': 'awaiting_payment',
          'intentId': 'pay_3',
          'checkoutUrl': 'https://checkout.chapa.co/pay/3',
        },
      ],
      '/payments/intents/pay_3': [
        {
          'bids': [_bidJson()],
          'receiptId': 'RCP-3',
          'totalPaidEtb': 20,
          'verifiedAt': '2026-12-10T10:01:00Z',
        },
      ],
    });
    final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
      ..httpClientAdapter = adapter;
    final repo = ApiBiddingRepository(
      ApiClient(config: _config, dio: dio),
      pollInterval: Duration.zero,
      pendingPayments: store,
      openPaymentPage: (_) async {
        // Saved right after the page opens; checked on the next poll.
        Future<void>.delayed(Duration.zero, () => whileOnPage = store.read());
        return true;
      },
    );

    await repo.submitVerifiedBid(
      auction: auction,
      amount: BidAmount.parse('4.56'),
      paymentMethod: PaymentProviderMethod.chapa,
      idempotencyKey: 'idem_3',
    );

    expect(whileOnPage?.intentId, 'pay_3');
    expect(whileOnPage?.auctionId, auction.id);
    expect(store.read(), isNull, reason: 'cleared once the ticket exists');
    expect((adapter.sent[checkoutPath()] as Map)['client'], 'app');
  });

  test('picks a payment back up after the app was closed', () async {
    final adapter = _ScriptedAdapter({
      '/payments/intents/pay_4': [
        {'status': 'awaiting_payment', 'intentId': 'pay_4'},
        {
          'bids': [_bidJson()],
          'paymentReference': 'AP4',
          'receiptId': 'RCP-4',
          'totalPaidEtb': 20,
          'idempotencyKey': 'idem_4',
          'verifiedAt': '2026-12-10T10:01:00Z',
        },
      ],
    });
    final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
      ..httpClientAdapter = adapter;
    final repo = ApiBiddingRepository(
      ApiClient(config: _config, dio: dio),
      pollInterval: Duration.zero,
    );

    final result = await repo.resumeHostedPayment('pay_4');

    expect(result.bids.single.ticketReference, 'NL-TKT-1');
    expect(result.receiptId, 'RCP-4');
    expect(adapter.calls, everyElement('GET /payments/intents/pay_4'));
  });
}
