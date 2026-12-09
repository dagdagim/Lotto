import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/auction_rules.dart';
import '../../../../core/providers/app_providers.dart';
import '../../domain/models/auction.dart';

/// How often the open app re-reads the catalogue from the server, so lots the
/// admin publishes (and price, time or status changes) appear on their own.
const liveCatalogueRefresh = Duration(seconds: 15);

class AuctionsNotifier extends AsyncNotifier<List<Auction>> {
  Timer? _superBidRolloverTimer;
  Timer? _pollTimer;
  AppLifecycleListener? _lifecycle;
  bool _disposed = false;

  @override
  Future<List<Auction>> build() async {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _superBidRolloverTimer?.cancel();
      _pollTimer?.cancel();
      _lifecycle?.dispose();
    });
    if (ref.read(useRemoteApiProvider)) _startLiveUpdates();
    final items = await ref.read(auctionRepositoryProvider).fetchAuctions();
    _scheduleSuperBidRollover(items);
    return items;
  }

  /// Polls while the app is on screen, pauses in the background, and
  /// refreshes the moment the user comes back.
  void _startLiveUpdates() {
    void startPolling() {
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        liveCatalogueRefresh,
        (_) => _refreshQuietly(),
      );
    }

    startPolling();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _refreshQuietly();
        startPolling();
      },
      onHide: () => _pollTimer?.cancel(),
    );
  }

  /// Swaps in the latest list without a loading state; on a network hiccup
  /// the current list stays and the next tick tries again.
  Future<void> _refreshQuietly() async {
    if (_disposed || state.isLoading) return;
    try {
      final items = await ref.read(auctionRepositoryProvider).fetchAuctions();
      if (_disposed) return;
      state = AsyncData(items);
      _scheduleSuperBidRollover(items);
    } catch (_) {
      // Keep showing what we have.
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    await _reload();
  }

  Future<void> _reload() async {
    final next = await AsyncValue.guard(
      () => ref.read(auctionRepositoryProvider).fetchAuctions(),
    );
    if (_disposed) return;
    state = next;
    final items = state.valueOrNull;
    if (items != null) _scheduleSuperBidRollover(items);
  }

  /// Reloads the moment the live Super Bid finishes so the next queued
  /// Super Bid replaces it without a manual refresh.
  void _scheduleSuperBidRollover(List<Auction> items) {
    _superBidRolloverTimer?.cancel();
    _superBidRolloverTimer = null;

    DateTime? nextClose;
    for (final auction in items) {
      if (!auction.isSuper || auction.status != AuctionStatus.live) continue;
      if (nextClose == null || auction.closesAt.isBefore(nextClose)) {
        nextClose = auction.closesAt;
      }
    }
    if (nextClose == null) return;

    var wait =
        nextClose.difference(DateTime.now()) + const Duration(seconds: 1);
    if (wait.isNegative) wait = Duration.zero;
    _superBidRolloverTimer = Timer(wait, _reload);
  }

  Future<void> setAdminFlash({
    required String auctionId,
    required bool enabled,
    Duration? duration,
  }) async {
    final repo = ref.read(auctionRepositoryProvider);
    await repo.setAdminFlash(
      auctionId: auctionId,
      enabled: enabled,
      duration: duration ?? AuctionRules.defaultAdminFlashWindow,
    );
    await _reload();
  }
}

final auctionsProvider = AsyncNotifierProvider<AuctionsNotifier, List<Auction>>(
  AuctionsNotifier.new,
);

final auctionByIdProvider = FutureProvider.family<Auction?, String>((
  ref,
  auctionId,
) async {
  final list = await ref.watch(auctionsProvider.future);
  for (final item in list) {
    if (item.id == auctionId) return item;
  }
  return ref.read(auctionRepositoryProvider).fetchAuctionById(auctionId);
});

class AuctionFilterState extends Equatable {
  const AuctionFilterState({
    this.searchQuery = '',
    this.category = 'all',
    this.statusFilter,
    this.flashOnly = false,
    this.superOnly = false,
    this.sortBy = AuctionSortOption.endingSoon,
  });

  final String searchQuery;
  final String category;
  final AuctionStatus? statusFilter;
  final bool flashOnly;
  final bool superOnly;
  final AuctionSortOption sortBy;

  AuctionFilterState copyWith({
    String? searchQuery,
    String? category,
    AuctionStatus? statusFilter,
    bool clearStatusFilter = false,
    bool? flashOnly,
    bool? superOnly,
    AuctionSortOption? sortBy,
  }) {
    return AuctionFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      category: category ?? this.category,
      statusFilter: clearStatusFilter
          ? null
          : (statusFilter ?? this.statusFilter),
      flashOnly: flashOnly ?? this.flashOnly,
      superOnly: superOnly ?? this.superOnly,
      sortBy: sortBy ?? this.sortBy,
    );
  }

  @override
  List<Object?> get props => [
    searchQuery,
    category,
    statusFilter,
    flashOnly,
    superOnly,
    sortBy,
  ];
}

final auctionFilterProvider = StateProvider<AuctionFilterState>((ref) {
  return const AuctionFilterState();
});

final filteredAuctionsProvider = Provider<AsyncValue<List<Auction>>>((ref) {
  final auctionsAsync = ref.watch(auctionsProvider);
  final filter = ref.watch(auctionFilterProvider);

  return auctionsAsync.whenData((items) {
    final query = filter.searchQuery.trim().toLowerCase();

    final filtered = items.where((auction) {
      if (filter.category != 'all' && auction.categoryKey != filter.category) {
        return false;
      }
      if (filter.statusFilter != null &&
          auction.status != filter.statusFilter) {
        return false;
      }
      if (filter.flashOnly && !auction.isFlash) {
        return false;
      }
      if (filter.superOnly && !auction.isSuper) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystack =
            '${auction.title} ${auction.subtitle} ${auction.categoryLabel} ${auction.lotCode}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (filter.sortBy) {
        case AuctionSortOption.endingSoon:
          if (a.status != b.status) {
            return a.status.index.compareTo(b.status.index);
          }
          return a.closesAt.compareTo(b.closesAt);
        case AuctionSortOption.newest:
          return b.createdAt.compareTo(a.createdAt);
        case AuctionSortOption.highestRetailValue:
          return b.retailValueEtb.compareTo(a.retailValueEtb);
        case AuctionSortOption.mostActive:
          return b.aggregateStats.totalTicketsIssued.compareTo(
            a.aggregateStats.totalTicketsIssued,
          );
      }
    });

    return filtered;
  });
});
