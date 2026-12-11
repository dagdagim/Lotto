import 'package:equatable/equatable.dart';

/// Where a member sends money for a wallet top-up.
enum DepositChannel {
  telebirr,
  cbe;

  String get title => switch (this) {
    DepositChannel.telebirr => 'Telebirr',
    DepositChannel.cbe => 'CBE',
  };

  static DepositChannel fromApi(String value) =>
      value == 'cbe' ? DepositChannel.cbe : DepositChannel.telebirr;
}

enum DepositStatus {
  pending,
  approved,
  rejected;

  String get label => switch (this) {
    DepositStatus.pending => 'Waiting for approval',
    DepositStatus.approved => 'Approved',
    DepositStatus.rejected => 'Not approved',
  };

  static DepositStatus fromApi(String value) =>
      DepositStatus.values.asNameMap()[value] ?? DepositStatus.pending;
}

class DepositAccount extends Equatable {
  const DepositAccount({
    required this.channel,
    required this.label,
    required this.accountNumber,
    this.accountName,
  });

  final DepositChannel channel;
  final String label;
  final String accountNumber;
  final String? accountName;

  factory DepositAccount.fromJson(Map<String, dynamic> j) => DepositAccount(
    channel: DepositChannel.fromApi(j['channel'] as String),
    label: j['label'] as String? ?? '',
    accountNumber: j['accountNumber'] as String,
    accountName: j['accountName'] as String?,
  );

  @override
  List<Object?> get props => [channel, label, accountNumber, accountName];
}

class WalletDeposit extends Equatable {
  const WalletDeposit({
    required this.id,
    required this.channel,
    required this.amountEtb,
    required this.status,
    required this.createdAt,
    this.approvedAmountEtb,
    this.transactionId,
    this.hasScreenshot = false,
    this.rejectionReason,
  });

  final String id;
  final DepositChannel channel;
  final double amountEtb;
  final double? approvedAmountEtb;
  final String? transactionId;
  final bool hasScreenshot;
  final DepositStatus status;
  final String? rejectionReason;
  final DateTime createdAt;

  factory WalletDeposit.fromJson(Map<String, dynamic> j) => WalletDeposit(
    id: j['id'] as String,
    channel: DepositChannel.fromApi(j['channel'] as String),
    amountEtb: (j['amountEtb'] as num).toDouble(),
    approvedAmountEtb: (j['approvedAmountEtb'] as num?)?.toDouble(),
    transactionId: j['transactionId'] as String?,
    hasScreenshot: j['hasScreenshot'] as bool? ?? false,
    status: DepositStatus.fromApi(j['status'] as String),
    rejectionReason: j['rejectionReason'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
  );

  @override
  List<Object?> get props => [
    id,
    channel,
    amountEtb,
    approvedAmountEtb,
    transactionId,
    hasScreenshot,
    status,
    rejectionReason,
    createdAt,
  ];
}

enum WalletEntryKind { deposit, ticketPurchase, refund }

class WalletTransaction extends Equatable {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.amountEtb,
    required this.balanceAfterEtb,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final WalletEntryKind kind;

  /// Positive for money in, negative for money out.
  final double amountEtb;
  final double balanceAfterEtb;
  final String note;
  final DateTime createdAt;

  factory WalletTransaction.fromJson(Map<String, dynamic> j) =>
      WalletTransaction(
        id: j['id'] as String,
        kind: switch (j['kind']) {
          'ticket_purchase' => WalletEntryKind.ticketPurchase,
          'refund' => WalletEntryKind.refund,
          _ => WalletEntryKind.deposit,
        },
        amountEtb: (j['amountEtb'] as num).toDouble(),
        balanceAfterEtb: (j['balanceAfterEtb'] as num).toDouble(),
        note: j['note'] as String? ?? '',
        createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
      );

  @override
  List<Object?> get props => [
    id,
    kind,
    amountEtb,
    balanceAfterEtb,
    note,
    createdAt,
  ];
}

class WalletSummary extends Equatable {
  const WalletSummary({
    required this.balanceEtb,
    required this.accounts,
    required this.deposits,
    required this.transactions,
    this.minDepositEtb = 10,
    this.maxDepositEtb = 100000,
  });

  final double balanceEtb;
  final List<DepositAccount> accounts;
  final List<WalletDeposit> deposits;
  final List<WalletTransaction> transactions;
  final double minDepositEtb;
  final double maxDepositEtb;

  double get pendingEtb => deposits
      .where((d) => d.status == DepositStatus.pending)
      .fold(0, (sum, d) => sum + d.amountEtb);

  factory WalletSummary.fromJson(Map<String, dynamic> j) => WalletSummary(
    balanceEtb: (j['balanceEtb'] as num).toDouble(),
    accounts: (j['accounts'] as List<dynamic>)
        .map((a) => DepositAccount.fromJson(a as Map<String, dynamic>))
        .toList(),
    deposits: (j['deposits'] as List<dynamic>)
        .map((d) => WalletDeposit.fromJson(d as Map<String, dynamic>))
        .toList(),
    transactions: (j['transactions'] as List<dynamic>? ?? const [])
        .map((t) => WalletTransaction.fromJson(t as Map<String, dynamic>))
        .toList(),
    minDepositEtb: (j['minDepositEtb'] as num?)?.toDouble() ?? 10,
    maxDepositEtb: (j['maxDepositEtb'] as num?)?.toDouble() ?? 100000,
  );

  @override
  List<Object?> get props => [
    balanceEtb,
    accounts,
    deposits,
    transactions,
    minDepositEtb,
    maxDepositEtb,
  ];
}

/// "40" for whole amounts, "40.50" otherwise.
String formatEtb(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);
