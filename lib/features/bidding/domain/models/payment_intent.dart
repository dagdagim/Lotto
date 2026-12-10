import 'package:equatable/equatable.dart';

import '../../../../core/utils/bid_amount.dart';
import 'bid_entry.dart';

enum PaymentProviderMethod {
  telebirr,
  cbeBirr,
  chapa,
  bankCard;

  String get title => switch (this) {
    PaymentProviderMethod.telebirr => 'Telebirr',
    PaymentProviderMethod.cbeBirr => 'CBE Birr',
    PaymentProviderMethod.chapa => 'Chapa Instant Pay',
    PaymentProviderMethod.bankCard => 'Visa / Mastercard',
  };

  /// Telebirr and CBE Birr direct (MeskelPay) are not live yet; on live
  /// servers they show as "Coming soon". Chapa and cards go through Chapa,
  /// whose page also offers Telebirr, CBE Birr, M-Pesa and banks.
  bool get comingSoon =>
      this == PaymentProviderMethod.telebirr ||
      this == PaymentProviderMethod.cbeBirr;

  String get subtitle => switch (this) {
    PaymentProviderMethod.telebirr => 'Instant mobile money authorization',
    PaymentProviderMethod.cbeBirr => 'Commercial Bank of Ethiopia mobile',
    PaymentProviderMethod.chapa => 'Local Ethiopian banks & wallets',
    PaymentProviderMethod.bankCard => '3D-Secure card verification',
  };
}

enum PaymentVerificationPhase {
  idle,
  creatingIntent,
  awaitingProviderConfirmation,
  verifyingServer,
  reconciling,
  accepted,
  failed,
}

/// Outcome returned ONLY by the backend after payment verification, ticket
/// issuance, and atomic bid acceptance complete.
class BidSubmissionResult extends Equatable {
  const BidSubmissionResult({
    required this.bidEntry,
    required this.paymentReference,
    required this.idempotencyKey,
    required this.verifiedAt,
    required this.isDemoSimulated,
  });

  final BidEntry bidEntry;
  final String paymentReference;
  final String idempotencyKey;
  final DateTime verifiedAt;
  final bool isDemoSimulated;

  BidAmount get amount => bidEntry.amount;

  @override
  List<Object?> get props => [
    bidEntry,
    paymentReference,
    idempotencyKey,
    verifiedAt,
    isDemoSimulated,
  ];
}

class BidBatchSubmissionResult extends Equatable {
  const BidBatchSubmissionResult({
    required this.bids,
    required this.paymentReference,
    required this.receiptId,
    required this.totalPaidEtb,
    required this.idempotencyKey,
    required this.verifiedAt,
    required this.isDemoSimulated,
  });

  factory BidBatchSubmissionResult.fromSingle(BidSubmissionResult result) {
    return BidBatchSubmissionResult(
      bids: [result.bidEntry],
      paymentReference: result.paymentReference,
      receiptId: result.bidEntry.receiptId,
      totalPaidEtb: result.bidEntry.ticketPriceEtb,
      idempotencyKey: result.idempotencyKey,
      verifiedAt: result.verifiedAt,
      isDemoSimulated: result.isDemoSimulated,
    );
  }

  final List<BidEntry> bids;
  final String paymentReference;
  final String receiptId;
  final int totalPaidEtb;
  final String idempotencyKey;
  final DateTime verifiedAt;
  final bool isDemoSimulated;

  @override
  List<Object?> get props => [
    bids,
    paymentReference,
    receiptId,
    totalPaidEtb,
    idempotencyKey,
    verifiedAt,
    isDemoSimulated,
  ];
}
