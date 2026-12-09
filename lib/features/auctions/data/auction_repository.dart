import '../../../core/constants/auction_rules.dart';
import '../domain/models/auction.dart';
import 'demo_catalog.dart';

abstract interface class AuctionRepository {
  Future<List<Auction>> fetchAuctions();
  Future<Auction?> fetchAuctionById(String auctionId);
  Future<Auction?> setAdminFlash({
    required String auctionId,
    required bool enabled,
    Duration duration = AuctionRules.defaultAdminFlashWindow,
  });
}

class DemoAuctionRepository implements AuctionRepository {
  DemoAuctionRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    final now = _clock();
    _auctions.addAll(DemoCatalog.buildAuctions(referenceNow: now));
    _superBidQueue.addAll(DemoCatalog.buildSuperBidQueue(referenceNow: now));
    for (final item in _auctions) {
      _originalClosesAt[item.id] = item.closesAt;
    }
    _advanceSuperBidQueue();
  }

  final DateTime Function() _clock;
  final List<Auction> _auctions = [];

  /// Super Bid lots that are not published yet. Only one Super Bid is live at
  /// a time; the next one is added when the current one finishes.
  final List<Auction> _superBidQueue = [];
  final Map<String, DateTime> _originalClosesAt = {};

  /// Closes a finished Super Bid and publishes the next queued one.
  void _advanceSuperBidQueue() {
    final now = _clock();

    for (var i = 0; i < _auctions.length; i++) {
      final auction = _auctions[i];
      if (auction.isSuper &&
          auction.status == AuctionStatus.live &&
          !auction.closesAt.isAfter(now)) {
        _auctions[i] = auction.copyWith(
          status: AuctionStatus.completed,
          winnerSummaryText: 'Super Bid closed • Winner verification pending',
        );
      }
    }

    final hasLiveSuper = _auctions.any(
      (a) => a.isSuper && a.status == AuctionStatus.live,
    );
    if (hasLiveSuper || _superBidQueue.isEmpty) return;

    final next = _superBidQueue.removeAt(0);
    final runLength = next.closesAt.difference(next.opensAt);
    final promoted = next.copyWith(
      status: AuctionStatus.live,
      opensAt: now,
      closesAt: now.add(runLength),
      createdAt: now,
    );
    _auctions.insert(0, promoted);
    _originalClosesAt[promoted.id] = promoted.closesAt;
  }

  @override
  Future<List<Auction>> fetchAuctions() async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    _advanceSuperBidQueue();
    return List<Auction>.unmodifiable(_auctions);
  }

  @override
  Future<Auction?> fetchAuctionById(String auctionId) async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    _advanceSuperBidQueue();
    for (final auction in _auctions) {
      if (auction.id == auctionId) return auction;
    }
    return null;
  }

  @override
  Future<Auction?> setAdminFlash({
    required String auctionId,
    required bool enabled,
    Duration duration = AuctionRules.defaultAdminFlashWindow,
  }) async {
    final index = _auctions.indexWhere((a) => a.id == auctionId);
    if (index == -1) return null;
    final current = _auctions[index];
    final next = enabled
        ? current.copyWith(
            status: AuctionStatus.live,
            isAdminFlash: true,
            flashDuration: duration,
            closesAt: _clock().add(duration),
          )
        : current.copyWith(
            isAdminFlash: false,
            clearFlashDuration: true,
            closesAt: _originalClosesAt[auctionId] ?? current.closesAt,
          );
    _auctions[index] = next;
    return next;
  }

  void incrementTicketCount(String auctionId) {
    final index = _auctions.indexWhere((a) => a.id == auctionId);
    if (index == -1) return;
    final current = _auctions[index];
    _auctions[index] = current.copyWith(
      aggregateStats: AuctionAggregateStats(
        totalTicketsIssued: current.aggregateStats.totalTicketsIssued + 1,
        uniqueParticipantsCount:
            current.aggregateStats.uniqueParticipantsCount + 1,
        isDemoEstimate: current.aggregateStats.isDemoEstimate,
      ),
    );
  }
}
