import 'package:equatable/equatable.dart';

import '../../../../core/constants/auction_rules.dart';

enum AuctionStatus {
  live,
  upcoming,
  completed;

  String get label => switch (this) {
    AuctionStatus.live => 'Live Now',
    AuctionStatus.upcoming => 'Upcoming',
    AuctionStatus.completed => 'Completed',
  };
}

enum AuctionCategory {
  all,
  electronics,
  vehicles,
  homeLiving,
  luxury,
  gaming;

  String get label => switch (this) {
    AuctionCategory.all => 'All Prizes',
    AuctionCategory.electronics => 'Electronics',
    AuctionCategory.vehicles => 'Mobility',
    AuctionCategory.homeLiving => 'Home & Coffee',
    AuctionCategory.luxury => 'Watches',
    AuctionCategory.gaming => 'Gaming',
  };
}

enum AuctionSortOption {
  endingSoon,
  newest,
  highestRetailValue,
  mostActive;

  String get label => switch (this) {
    AuctionSortOption.endingSoon => 'Ending Soon',
    AuctionSortOption.newest => 'Newly Added',
    AuctionSortOption.highestRetailValue => 'Highest Prize Value',
    AuctionSortOption.mostActive => 'Most Tickets Issued',
  };
}

class ProductSpec extends Equatable {
  const ProductSpec({required this.label, required this.value});

  final String label;
  final String value;

  @override
  List<Object?> get props => [label, value];
}

/// Publicly approved aggregate statistics ONLY.
///
/// Never exposes competitor bid amounts, bid frequency, or availability hints.
class AuctionAggregateStats extends Equatable {
  const AuctionAggregateStats({
    required this.totalTicketsIssued,
    required this.uniqueParticipantsCount,
    required this.isDemoEstimate,
  });

  final int totalTicketsIssued;
  final int uniqueParticipantsCount;
  final bool isDemoEstimate;

  @override
  List<Object?> get props => [
    totalTicketsIssued,
    uniqueParticipantsCount,
    isDemoEstimate,
  ];
}

class Auction extends Equatable {
  const Auction({
    required this.id,
    required this.lotCode,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.category,
    this.categorySlug,
    this.categoryName,
    required this.status,
    required this.retailValueEtb,
    required this.ticketPriceEtb,
    required this.imageAssets,
    required this.condition,
    required this.warrantySummary,
    required this.specs,
    required this.opensAt,
    required this.closesAt,
    required this.createdAt,
    required this.aggregateStats,
    this.isFeatured = false,
    this.isNew = false,
    this.isAdminFlash = false,
    this.flashDuration,
    this.isSuperBid = false,
    this.winnerSummaryText,
  });

  final String id;
  final String lotCode;
  final String title;
  final String subtitle;
  final String description;
  final AuctionCategory category;
  final String? categorySlug;
  final String? categoryName;
  final AuctionStatus status;
  final int retailValueEtb;
  final int ticketPriceEtb;
  final List<String> imageAssets;
  final String condition;
  final String warrantySummary;
  final List<ProductSpec> specs;
  final DateTime opensAt;
  final DateTime closesAt;
  final DateTime createdAt;
  final AuctionAggregateStats aggregateStats;
  final bool isFeatured;
  final bool isNew;
  final bool isAdminFlash;
  final Duration? flashDuration;
  final bool isSuperBid;
  final String? winnerSummaryText;

  String get categoryKey => categorySlug ?? category.name;
  String get categoryLabel => categoryName ?? category.label;

  String get primaryImage => imageAssets.first;

  /// Short catalogue number, e.g. `LOT-2026-021` -> `021`.
  String get lotNumber {
    final parts = lotCode.split('-');
    return parts.isEmpty ? lotCode : parts.last;
  }

  Duration get remainingTime {
    final diff = closesAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get isAcceptingBids {
    final now = DateTime.now();
    return status == AuctionStatus.live && closesAt.isAfter(now);
  }

  bool get isEndingSoon {
    if (status != AuctionStatus.live) return false;
    final remaining = remainingTime;
    return remaining > Duration.zero && remaining <= const Duration(hours: 12);
  }

  /// Active in Flash Deals when live with <= 2 days remaining, or when an
  /// admin marks the item for a short-stay flash window.
  bool get isFlash {
    if (status != AuctionStatus.live) return false;
    final remaining = remainingTime;
    if (remaining <= Duration.zero) return false;
    return isAdminFlash || remaining <= AuctionRules.flashThreshold;
  }

  /// Flagship high-value lots (cars / 1M+ ETB prizes or marked Super Bid).
  bool get isSuper {
    if (status == AuctionStatus.completed) return false;
    return isSuperBid || retailValueEtb >= 1000000;
  }

  /// Normalized remaining ratio (0.08..1.0) inside the flash window bar.
  double get flashRemainingRatio {
    final window = flashDuration ?? AuctionRules.flashThreshold;
    if (window.inSeconds <= 0) return 0.1;
    return (remainingTime.inSeconds / window.inSeconds).clamp(0.08, 1.0);
  }

  Auction copyWith({
    AuctionStatus? status,
    DateTime? opensAt,
    DateTime? closesAt,
    DateTime? createdAt,
    AuctionAggregateStats? aggregateStats,
    bool? isAdminFlash,
    Duration? flashDuration,
    bool clearFlashDuration = false,
    bool? isSuperBid,
    String? winnerSummaryText,
  }) {
    return Auction(
      id: id,
      lotCode: lotCode,
      title: title,
      subtitle: subtitle,
      description: description,
      category: category,
      categorySlug: categorySlug,
      categoryName: categoryName,
      status: status ?? this.status,
      retailValueEtb: retailValueEtb,
      ticketPriceEtb: ticketPriceEtb,
      imageAssets: imageAssets,
      condition: condition,
      warrantySummary: warrantySummary,
      specs: specs,
      opensAt: opensAt ?? this.opensAt,
      closesAt: closesAt ?? this.closesAt,
      createdAt: createdAt ?? this.createdAt,
      aggregateStats: aggregateStats ?? this.aggregateStats,
      isFeatured: isFeatured,
      isNew: isNew,
      isAdminFlash: isAdminFlash ?? this.isAdminFlash,
      flashDuration: clearFlashDuration
          ? null
          : (flashDuration ?? this.flashDuration),
      isSuperBid: isSuperBid ?? this.isSuperBid,
      winnerSummaryText: winnerSummaryText ?? this.winnerSummaryText,
    );
  }

  @override
  List<Object?> get props => [
    id,
    lotCode,
    title,
    subtitle,
    description,
    category,
    categorySlug,
    categoryName,
    status,
    retailValueEtb,
    ticketPriceEtb,
    imageAssets,
    condition,
    warrantySummary,
    specs,
    opensAt,
    closesAt,
    createdAt,
    aggregateStats,
    isFeatured,
    isNew,
    isAdminFlash,
    flashDuration,
    isSuperBid,
    winnerSummaryText,
  ];
}
