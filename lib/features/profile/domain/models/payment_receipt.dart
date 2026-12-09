import 'package:equatable/equatable.dart';

enum ReceiptStatus {
  verified,
  pendingReconciliation,
  refunded;

  String get label => switch (this) {
    ReceiptStatus.verified => 'Verified & Ticket Issued',
    ReceiptStatus.pendingReconciliation => 'Reconciling',
    ReceiptStatus.refunded => 'Refunded',
  };
}

class PaymentReceipt extends Equatable {
  const PaymentReceipt({
    required this.receiptId,
    required this.providerReference,
    required this.ticketReference,
    required this.auctionId,
    required this.auctionTitle,
    required this.amountPaidEtb,
    required this.paymentMethod,
    required this.status,
    required this.issuedAt,
    this.ticketReferences = const [],
  });

  final String receiptId;
  final String providerReference;
  final String ticketReference;
  final String auctionId;
  final String auctionTitle;
  final int amountPaidEtb;
  final String paymentMethod;
  final ReceiptStatus status;
  final DateTime issuedAt;
  final List<String> ticketReferences;

  @override
  List<Object?> get props => [
    receiptId,
    providerReference,
    ticketReference,
    auctionId,
    auctionTitle,
    amountPaidEtb,
    paymentMethod,
    status,
    issuedAt,
    ticketReferences,
  ];
}
