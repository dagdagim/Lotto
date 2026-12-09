import 'package:equatable/equatable.dart';

import '../../../../core/utils/bid_amount.dart';

class WinnerAnnouncement extends Equatable {
  const WinnerAnnouncement({
    required this.id,
    required this.auctionId,
    required this.lotCode,
    required this.productTitle,
    required this.productImage,
    required this.retailValueEtb,
    required this.winningBid,
    required this.officialStatusLabel,
    required this.closedAt,
    required this.winnerDisplayLabel,
    required this.winnerCity,
    required this.totalVerifiedEntries,
    this.hasWinnerPublicConsent = true,
  });

  final String id;
  final String auctionId;
  final String lotCode;
  final String productTitle;
  final String productImage;
  final int retailValueEtb;
  final BidAmount winningBid;
  final String officialStatusLabel;
  final DateTime closedAt;

  /// Only non-identifying or consented winner display label (never full PII
  /// or any other participant's bid history).
  final String winnerDisplayLabel;
  final String winnerCity;
  final int totalVerifiedEntries;
  final bool hasWinnerPublicConsent;

  String get publicWinnerLine => hasWinnerPublicConsent
      ? '$winnerDisplayLabel • $winnerCity'
      : 'Verified Winner • Identity Protected';

  @override
  List<Object?> get props => [
    id,
    auctionId,
    lotCode,
    productTitle,
    productImage,
    retailValueEtb,
    winningBid,
    officialStatusLabel,
    closedAt,
    winnerDisplayLabel,
    winnerCity,
    totalVerifiedEntries,
    hasWinnerPublicConsent,
  ];
}
