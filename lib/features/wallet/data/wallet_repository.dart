import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_errors.dart';
import '../domain/models/wallet.dart';

/// A transfer screenshot picked on the phone or in the browser.
class DepositScreenshot {
  const DepositScreenshot({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}

abstract interface class WalletRepository {
  Future<WalletSummary> fetchWallet();

  /// Claims a top-up sent to [channel]. Needs a [transactionId], a
  /// [screenshot], or both. An admin approves it before the money shows.
  Future<WalletDeposit> submitDeposit({
    required DepositChannel channel,
    required double amountEtb,
    String? transactionId,
    DepositScreenshot? screenshot,
  });
}

/// `GET /wallet/me` and `POST /wallet/deposits` (multipart).
class ApiWalletRepository implements WalletRepository {
  ApiWalletRepository(this._api);

  final ApiClient _api;

  @override
  Future<WalletSummary> fetchWallet() => guardApi(() async {
    final res = await _api.get<Map<String, dynamic>>('/wallet/me');
    return WalletSummary.fromJson(res.data!);
  });

  @override
  Future<WalletDeposit> submitDeposit({
    required DepositChannel channel,
    required double amountEtb,
    String? transactionId,
    DepositScreenshot? screenshot,
  }) => guardApi(() async {
    final form = FormData.fromMap({
      'channel': channel.name,
      'amountEtb': amountEtb.toString(),
      if (transactionId != null && transactionId.trim().isNotEmpty)
        'transactionId': transactionId.trim(),
      if (screenshot != null)
        'screenshot': MultipartFile.fromBytes(
          screenshot.bytes,
          filename: screenshot.fileName,
          contentType: DioMediaType.parse(screenshot.mimeType),
        ),
    });
    final res = await _api.post<Map<String, dynamic>>(
      '/wallet/deposits',
      data: form,
    );
    return WalletDeposit.fromJson(res.data!);
  });
}

/// Offline demo: a starting balance, and deposits that wait for approval.
class DemoWalletRepository implements WalletRepository {
  double _balance = 500;
  final List<WalletDeposit> _deposits = [];

  static const accounts = [
    DepositAccount(
      channel: DepositChannel.telebirr,
      label: 'Telebirr',
      accountNumber: '0916466693',
    ),
    DepositAccount(
      channel: DepositChannel.cbe,
      label: 'CBE (Commercial Bank of Ethiopia)',
      accountNumber: '1000281513536',
    ),
  ];

  @override
  Future<WalletSummary> fetchWallet() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return WalletSummary(
      balanceEtb: _balance,
      accounts: accounts,
      deposits: List.unmodifiable(_deposits),
      transactions: const [],
    );
  }

  /// Demo checkout: spends from the demo balance.
  void spend(double amountEtb) => _balance -= amountEtb;

  @override
  Future<WalletDeposit> submitDeposit({
    required DepositChannel channel,
    required double amountEtb,
    String? transactionId,
    DepositScreenshot? screenshot,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if ((transactionId ?? '').trim().isEmpty && screenshot == null) {
      throw const ValidationFailure(
        message: 'Add the transaction ID or a screenshot of the transfer.',
        code: 'PROOF_REQUIRED',
      );
    }
    final deposit = WalletDeposit(
      id: 'dep_demo_${_deposits.length + 1}',
      channel: channel,
      amountEtb: amountEtb,
      transactionId: transactionId?.trim(),
      hasScreenshot: screenshot != null,
      status: DepositStatus.pending,
      createdAt: DateTime.now(),
    );
    _deposits.insert(0, deposit);
    return deposit;
  }
}
