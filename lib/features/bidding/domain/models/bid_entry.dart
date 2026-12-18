import 'package:equatable/equatable.dart';

import '../../../../core/utils/bid_amount.dart';

/// Post-acceptance bid status.
///
/// CRITICAL BUSINESS RULE: Never computed or surfaced before payment
/// verification and backend bid acceptance complete.
enum BidStatus {
  currentlyUnique,
  duplicate,
  won,
  notWon,
  closedNoWinner;

  String get badgeLabel => switch (this) {
    BidStatus.currentlyUnique => 'CURRENTLY UNIQUE',
    BidStatus.duplicate => 'DUPLICATE',
    BidStatus.won => 'WINNING BID',
    BidStatus.notWon => 'NOT SELECTED',
    BidStatus.closedNoWinner => 'NO UNIQUE WINNER',
  };

  bool get isActive =>
      this == BidStatus.currentlyUnique || this == BidStatus.duplicate;
}

class BidEntry extends Equatable {
  const BidEntry({
    required this.id,
    required this.auctionId,
    required this.auctionTitle,
    required this.auctionImage,
    required this.ticketReference,
    required this.receiptId,
    required this.amount,
    required this.ticketPriceEtb,
    required this.status,
    required this.submittedAt,
    required this.auctionClosesAt,
    this.wasPreviouslyUnique = false,
    this.statusUpdatedAt,
    this.paymentMethodLabel = 'Telebirr',
    this.isFree = false,
    this.winningAmount,
  });

  final String id;
  final String auctionId;
  final String auctionTitle;
  final String auctionImage;
  final String ticketReference;
  final String receiptId;
  final BidAmount amount;
  final int ticketPriceEtb;
  final BidStatus status;
  final DateTime submittedAt;
  final DateTime auctionClosesAt;
  final bool wasPreviouslyUnique;
  final DateTime? statusUpdatedAt;
  final String paymentMethodLabel;

  /// The member's 10th, 20th, ... ticket on this prize: it cost nothing.
  final bool isFree;

  /// The prize's winning number (lowest unique bid), once it closed with a
  /// winner. Null while it is open, and when it closed without one.
  final BidAmount? winningAmount;

  /// The prize has closed and been settled.
  bool get isSettled => !status.isActive;

  BidEntry copyWith({
    BidStatus? status,
    bool? wasPreviouslyUnique,
    DateTime? statusUpdatedAt,
  }) {
    return BidEntry(
      id: id,
      auctionId: auctionId,
      auctionTitle: auctionTitle,
      auctionImage: auctionImage,
      ticketReference: ticketReference,
      receiptId: receiptId,
      amount: amount,
      ticketPriceEtb: ticketPriceEtb,
      status: status ?? this.status,
      submittedAt: submittedAt,
      auctionClosesAt: auctionClosesAt,
      wasPreviouslyUnique: wasPreviouslyUnique ?? this.wasPreviouslyUnique,
      statusUpdatedAt: statusUpdatedAt ?? this.statusUpdatedAt,
      paymentMethodLabel: paymentMethodLabel,
      isFree: isFree,
      winningAmount: winningAmount,
    );
  }

  @override
  List<Object?> get props => [
    id,
    auctionId,
    auctionTitle,
    auctionImage,
    ticketReference,
    receiptId,
    amount,
    ticketPriceEtb,
    status,
    submittedAt,
    auctionClosesAt,
    wasPreviouslyUnique,
    statusUpdatedAt,
    paymentMethodLabel,
    isFree,
    winningAmount,
  ];
}
