import '../../../core/constants/auction_rules.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_errors.dart';
import '../domain/models/auction.dart';
import 'auction_repository.dart';

/// Auctions from the Nati Lotto API (`GET /auctions`, `GET /auctions/:id`).
class ApiAuctionRepository implements AuctionRepository {
  ApiAuctionRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Auction>> fetchAuctions() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/auctions');
    return res.data!
        .map((j) => auctionFromJson(j as Map<String, dynamic>, _api))
        .toList();
  });

  @override
  Future<Auction?> fetchAuctionById(String auctionId) async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/auctions/$auctionId');
      return auctionFromJson(res.data!, _api);
    } catch (error) {
      final failure = mapApiError(error);
      if (failure.code == 'AUCTION_NOT_FOUND') return null;
      throw failure;
    }
  }

  /// Admin Flash is managed from the admin web, never from the app.
  @override
  Future<Auction?> setAdminFlash({
    required String auctionId,
    required bool enabled,
    Duration duration = AuctionRules.defaultAdminFlashWindow,
  }) {
    throw UnsupportedError('Admin Flash is managed from the admin web.');
  }
}

Auction auctionFromJson(Map<String, dynamic> j, ApiClient api) {
  final stats = j['aggregateStats'] as Map<String, dynamic>;
  final flashMinutes = j['flashDurationMinutes'] as num?;
  final images = (j['imageUrls'] as List<dynamic>)
      .map((e) => api.resolveMedia(e as String))
      .toList();
  final categoryKey = j['category'] as String;
  return Auction(
    id: j['id'] as String,
    lotCode: j['lotCode'] as String,
    title: j['title'] as String,
    subtitle: j['subtitle'] as String? ?? '',
    description: j['description'] as String? ?? '',
    category:
        AuctionCategory.values.asNameMap()[categoryKey] ??
        AuctionCategory.electronics,
    categorySlug: categoryKey,
    categoryName: j['categoryName'] as String?,
    status:
        AuctionStatus.values.asNameMap()[j['status']] ??
        AuctionStatus.completed,
    retailValueEtb: (j['retailValueEtb'] as num).toInt(),
    ticketPriceEtb: (j['ticketPriceEtb'] as num).toInt(),
    imageAssets: images.isEmpty ? const [''] : images,
    condition: j['condition'] as String? ?? '',
    warrantySummary: j['warrantySummary'] as String? ?? '',
    specs: (j['specs'] as List<dynamic>? ?? const [])
        .map(
          (s) => ProductSpec(
            label: (s as Map<String, dynamic>)['label'] as String,
            value: s['value'] as String,
          ),
        )
        .toList(),
    opensAt: DateTime.parse(j['opensAt'] as String).toLocal(),
    closesAt: DateTime.parse(j['closesAt'] as String).toLocal(),
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
    aggregateStats: AuctionAggregateStats(
      totalTicketsIssued: (stats['totalTicketsIssued'] as num).toInt(),
      uniqueParticipantsCount: (stats['uniqueParticipantsCount'] as num)
          .toInt(),
      isDemoEstimate: stats['isDemoEstimate'] as bool? ?? false,
    ),
    isFeatured: j['isFeatured'] as bool? ?? false,
    isNew: j['isNew'] as bool? ?? false,
    isAdminFlash: j['isAdminFlash'] as bool? ?? false,
    flashDuration: flashMinutes == null
        ? null
        : Duration(minutes: flashMinutes.toInt()),
    isSuperBid: j['isSuperBid'] as bool? ?? false,
    winnerSummaryText: j['winnerSummaryText'] as String?,
  );
}
