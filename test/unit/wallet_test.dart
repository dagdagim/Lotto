import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/errors/app_failure.dart';
import 'package:nati_lotto/core/network/api_client.dart';
import 'package:nati_lotto/core/network/api_errors.dart';
import 'package:nati_lotto/features/bidding/domain/models/payment_intent.dart';
import 'package:nati_lotto/features/wallet/data/wallet_repository.dart';
import 'package:nati_lotto/features/wallet/domain/models/wallet.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final (int, Map<String, dynamic>) Function(RequestOptions options) respond;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    final (status, body) = respond(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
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

ApiWalletRepository _repo(_Adapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
    ..httpClientAdapter = adapter;
  return ApiWalletRepository(ApiClient(config: _config, dio: dio));
}

final _deposit = {
  'id': 'dep_1',
  'channel': 'telebirr',
  'amountEtb': 100,
  'approvedAmountEtb': null,
  'transactionId': 'TB123',
  'hasScreenshot': true,
  'status': 'pending',
  'rejectionReason': null,
  'createdAt': '2026-12-11T08:00:00Z',
  'reviewedAt': null,
};

void main() {
  test('reads balance, accounts, deposits and activity', () async {
    final adapter = _Adapter(
      (_) => (
        200,
        {
          'balanceEtb': 40.5,
          'minDepositEtb': 10,
          'maxDepositEtb': 100000,
          'accounts': [
            {
              'channel': 'telebirr',
              'label': 'Telebirr',
              'accountNumber': '0916466693',
              'accountName': null,
            },
            {
              'channel': 'cbe',
              'label': 'CBE',
              'accountNumber': '1000281513536',
              'accountName': null,
            },
          ],
          'deposits': [_deposit],
          'transactions': [
            {
              'id': 'wlt_1',
              'kind': 'ticket_purchase',
              'amountEtb': -40,
              'balanceAfterEtb': 40.5,
              'note': 'Tickets for LOT-2026-101',
              'createdAt': '2026-12-11T09:00:00Z',
            },
          ],
        },
      ),
    );
    final wallet = await _repo(adapter).fetchWallet();
    expect(adapter.last!.path, '/wallet/me');
    expect(wallet.balanceEtb, 40.5);
    expect(wallet.accounts.map((a) => a.accountNumber), [
      '0916466693',
      '1000281513536',
    ]);
    expect(wallet.accounts.last.channel, DepositChannel.cbe);
    expect(wallet.pendingEtb, 100);
    expect(wallet.transactions.single.kind, WalletEntryKind.ticketPurchase);
    expect(formatEtb(wallet.balanceEtb), '40.50');
  });

  test('sends a deposit as multipart with the screenshot', () async {
    final adapter = _Adapter((_) => (201, _deposit));
    final deposit = await _repo(adapter).submitDeposit(
      channel: DepositChannel.telebirr,
      amountEtb: 100,
      transactionId: ' TB123 ',
      screenshot: DepositScreenshot(
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'shot.png',
        mimeType: 'image/png',
      ),
    );
    final form = adapter.last!.data as FormData;
    expect(adapter.last!.path, '/wallet/deposits');
    expect(Map.fromEntries(form.fields), {
      'channel': 'telebirr',
      'amountEtb': '100.0',
      'transactionId': 'TB123',
    });
    expect(form.files.single.key, 'screenshot');
    expect(form.files.single.value.contentType.toString(), 'image/png');
    expect(deposit.status, DepositStatus.pending);
  });

  test('a too-low balance comes back as a payment failure with its hint', () {
    final failure = mapApiError(
      DioException(
        requestOptions: RequestOptions(),
        response: Response(
          requestOptions: RequestOptions(),
          statusCode: 402,
          data: {
            'code': 'INSUFFICIENT_WALLET_BALANCE',
            'message': 'Your wallet balance is too low for this order.',
            'recoveryHint': 'You have 0 ETB and need 40 ETB.',
          },
        ),
      ),
    );
    expect(failure, isA<PaymentFailure>());
    expect(failure.recoveryHint, contains('need 40 ETB'));
  });

  test('only the wallet is open while providers are in test mode', () {
    expect(
      PaymentProviderMethod.values.where((m) => !m.comingSoon),
      [PaymentProviderMethod.wallet],
    );
  });

  test('the demo wallet refuses a deposit without proof', () async {
    expect(
      () => DemoWalletRepository().submitDeposit(
        channel: DepositChannel.cbe,
        amountEtb: 50,
      ),
      throwsA(isA<ValidationFailure>()),
    );
  });
}
