import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/widgets/auction_card.dart';
import '../../../../core/widgets/nati_bottom_sheet.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../domain/models/auction.dart';
import '../providers/auction_providers.dart';

class AuctionsScreen extends ConsumerStatefulWidget {
  const AuctionsScreen({super.key});

  @override
  ConsumerState<AuctionsScreen> createState() => _AuctionsScreenState();
}

class _AuctionsScreenState extends ConsumerState<AuctionsScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(auctionFilterProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSortSheet(BuildContext context, AuctionSortOption currentSort) {
    showNatiBottomSheet<void>(
      context: context,
      title: 'Sort',
      builder: (sheetCtx) {
        final colors = sheetCtx.natiColors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: AuctionSortOption.values.map((option) {
            final selected = option == currentSort;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: NatiSpacing.xs,
              ),
              minVerticalPadding: 14,
              leading: Icon(
                selected ? LucideIcons.circleCheck : LucideIcons.circle,
                color: selected ? colors.accentText : colors.textTertiary,
              ),
              title: Text(option.label),
              onTap: () {
                ref.read(auctionFilterProvider.notifier).state = ref
                    .read(auctionFilterProvider)
                    .copyWith(sortBy: option);
                Navigator.of(sheetCtx).pop();
              },
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final filter = ref.watch(auctionFilterProvider);
    final auctionsAsync = ref.watch(filteredAuctionsProvider);
    final catalog =
        ref.watch(auctionsProvider).valueOrNull ?? const <Auction>[];
    final categoryOptions = <String, String>{
      for (final category in AuctionCategory.values)
        if (category != AuctionCategory.all) category.name: category.label,
    };
    for (final auction in catalog) {
      categoryOptions.putIfAbsent(
        auction.categoryKey,
        () => auction.categoryLabel,
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);
            final columns = NatiSpacing.catalogGridColumns(
              (constraints.maxWidth > maxWidth
                      ? maxWidth
                      : constraints.maxWidth) -
                  horizontalPad * 2,
            );

            return RefreshIndicator(
              onRefresh: () => ref.read(auctionsProvider.notifier).refresh(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      NatiSpacing.md,
                      horizontalPad,
                      NatiSpacing.sm,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Auctions',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.displayLarge,
                                    ),
                                  ),
                                  const SizedBox(width: NatiSpacing.xs),
                                  Semantics(
                                    button: true,
                                    label:
                                        'Sort auctions: ${filter.sortBy.label}',
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      child: Material(
                                        color: colors.surface,
                                        shape: CircleBorder(
                                          side: BorderSide(
                                            color: colors.border,
                                          ),
                                        ),
                                        child: InkWell(
                                          onTap: () => _openSortSheet(
                                            context,
                                            filter.sortBy,
                                          ),
                                          customBorder: const CircleBorder(),
                                          child: Padding(
                                            padding: const EdgeInsets.all(13),
                                            child: Icon(
                                              LucideIcons.slidersHorizontal,
                                              size: NatiIconSizes.md,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: NatiSpacing.sm),
                              TextField(
                                controller: _searchController,
                                onChanged: (val) {
                                  ref
                                      .read(auctionFilterProvider.notifier)
                                      .state = filter.copyWith(
                                    searchQuery: val,
                                  );
                                },
                                decoration: InputDecoration(
                                  hintText: 'Search',
                                  border: OutlineInputBorder(
                                    borderRadius: NatiRadii.borderMd,
                                    borderSide: BorderSide(
                                      color: colors.border,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: NatiRadii.borderMd,
                                    borderSide: BorderSide(
                                      color: colors.border,
                                    ),
                                  ),
                                  prefixIcon: Icon(
                                    LucideIcons.search,
                                    size: NatiIconSizes.md,
                                    color: colors.textTertiary,
                                  ),
                                  suffixIcon: filter.searchQuery.isNotEmpty
                                      ? IconButton(
                                          tooltip: 'Clear search',
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: const Icon(
                                            LucideIcons.x,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            ref
                                                .read(
                                                  auctionFilterProvider
                                                      .notifier,
                                                )
                                                .state = filter.copyWith(
                                              searchQuery: '',
                                            );
                                          },
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.sm),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _EditorialPill(
                                      label: 'All',
                                      selected:
                                          !filter.flashOnly &&
                                          !filter.superOnly &&
                                          filter.statusFilter == null,
                                      onTap: () =>
                                          ref
                                              .read(
                                                auctionFilterProvider.notifier,
                                              )
                                              .state = filter.copyWith(
                                            clearStatusFilter: true,
                                            flashOnly: false,
                                            superOnly: false,
                                          ),
                                    ),
                                    _EditorialPill(
                                      label: 'Super Bid',
                                      icon: LucideIcons.crown,
                                      useAmber: true,
                                      selected: filter.superOnly,
                                      onTap: () =>
                                          ref
                                              .read(
                                                auctionFilterProvider.notifier,
                                              )
                                              .state = filter.copyWith(
                                            clearStatusFilter: true,
                                            superOnly: !filter.superOnly,
                                            flashOnly: false,
                                          ),
                                    ),
                                    _EditorialPill(
                                      label: 'Flash ≤ 2d',
                                      icon: LucideIcons.zap,
                                      useAmber: true,
                                      selected: filter.flashOnly,
                                      onTap: () =>
                                          ref
                                              .read(
                                                auctionFilterProvider.notifier,
                                              )
                                              .state = filter.copyWith(
                                            clearStatusFilter: true,
                                            flashOnly: !filter.flashOnly,
                                            superOnly: false,
                                          ),
                                    ),
                                    ...AuctionStatus.values.map((status) {
                                      return _EditorialPill(
                                        label: status.label,
                                        selected:
                                            !filter.flashOnly &&
                                            !filter.superOnly &&
                                            filter.statusFilter == status,
                                        onTap: () =>
                                            ref
                                                .read(
                                                  auctionFilterProvider
                                                      .notifier,
                                                )
                                                .state = filter.copyWith(
                                              statusFilter: status,
                                              flashOnly: false,
                                              superOnly: false,
                                            ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    _EditorialPill(
                                      label: 'All Prizes',
                                      selected: filter.category == 'all',
                                      useCobalt: true,
                                      onTap: () =>
                                          ref
                                              .read(
                                                auctionFilterProvider.notifier,
                                              )
                                              .state = filter.copyWith(
                                            category: 'all',
                                          ),
                                    ),
                                    ...categoryOptions.entries.map((entry) {
                                      return _EditorialPill(
                                        label: entry.value,
                                        selected: filter.category == entry.key,
                                        useCobalt: true,
                                        onTap: () =>
                                            ref
                                                .read(
                                                  auctionFilterProvider
                                                      .notifier,
                                                )
                                                .state = filter.copyWith(
                                              category: entry.key,
                                            ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      NatiSpacing.xs,
                      horizontalPad,
                      108,
                    ),
                    sliver: auctionsAsync.when(
                      loading: () => SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: const Column(
                              children: [
                                NatiAuctionCardSkeleton(),
                                SizedBox(height: NatiSpacing.sm),
                                NatiAuctionCardSkeleton(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      error: (_, __) => SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: NatiEmptyState.error(
                              message: 'Unable to load auctions.',
                              onRetry: () =>
                                  ref.read(auctionsProvider.notifier).refresh(),
                            ),
                          ),
                        ),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: maxWidth),
                                child: NatiEmptyState(
                                  icon: LucideIcons.searchX,
                                  title: 'No matches',
                                  message: 'Try clearing search or filters.',
                                  actionLabel: 'Reset',
                                  onAction: () {
                                    _searchController.clear();
                                    ref
                                            .read(
                                              auctionFilterProvider.notifier,
                                            )
                                            .state =
                                        const AuctionFilterState();
                                  },
                                ),
                              ),
                            ),
                          );
                        }

                        final rowCount = (items.length / columns).ceil();
                        return SliverList.builder(
                          itemCount: rowCount,
                          itemBuilder: (context, rowIndex) {
                            final start = rowIndex * columns;
                            final slice = items
                                .skip(start)
                                .take(columns)
                                .toList();
                            return Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: maxWidth),
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: NatiSpacing.sm,
                                  ),
                                  child: columns == 1
                                      ? AuctionCard(
                                          auction: slice.first,
                                          heroTag:
                                              'catalog-auction-${slice.first.id}',
                                          onTap: () => context.push(
                                            '/auctions/${slice.first.id}?hero=catalog-auction-${slice.first.id}',
                                          ),
                                        )
                                      : IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              for (
                                                var j = 0;
                                                j < columns;
                                                j++
                                              ) ...[
                                                Expanded(
                                                  child: j < slice.length
                                                      ? AuctionCard(
                                                          auction: slice[j],
                                                          compact: true,
                                                          heroTag:
                                                              'catalog-auction-${slice[j].id}',
                                                          onTap: () => context.push(
                                                            '/auctions/${slice[j].id}?hero=catalog-auction-${slice[j].id}',
                                                          ),
                                                        )
                                                      : const SizedBox.shrink(),
                                                ),
                                                if (j < columns - 1)
                                                  const SizedBox(
                                                    width: NatiSpacing.sm,
                                                  ),
                                              ],
                                            ],
                                          ),
                                        ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EditorialPill extends StatelessWidget {
  const _EditorialPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.useCobalt = false,
    this.useAmber = false,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool useCobalt;
  final bool useAmber;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (useCobalt) {
      return _CategoryTab(label: label, selected: selected, onTap: onTap);
    }

    final Color activeBg;
    final Color activeFg;
    final Color activeBorder;
    if (useAmber) {
      activeBg = colors.amberTint;
      activeFg = colors.onAmberTint;
      activeBorder = colors.amber.withValues(alpha: 0.45);
    } else if (useCobalt) {
      activeBg = colors.accentTint;
      activeFg = colors.onAccentTint;
      activeBorder = colors.accent.withValues(alpha: 0.35);
    } else {
      activeBg = isDark ? colors.textPrimary : colors.inkDark;
      activeFg = isDark ? colors.background : Colors.white;
      activeBorder = activeBg;
    }

    return Padding(
      padding: const EdgeInsets.only(right: NatiSpacing.xs),
      child: Semantics(
        button: true,
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: NatiCard(
            onTap: onTap,
            elevated: false,
            backgroundColor: selected ? activeBg : colors.surface,
            borderColor: selected ? activeBorder : colors.border,
            borderRadius: NatiRadii.borderSm,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 13.5,
                    color: selected ? activeFg : colors.amberText,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 12.5,
                    color: selected ? activeFg : colors.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Category filter drawn as a catalogue section tab: ink label with a
/// vermilion underline when selected.
class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: NatiRadii.borderXs,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 18, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(
                    fontSize: 13.5,
                    color: selected ? colors.textPrimary : colors.textTertiary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedContainer(
                  duration: NatiMotion.effectiveDuration(
                    context,
                    NatiMotion.normal,
                  ),
                  curve: NatiMotion.enterCurve,
                  height: 2,
                  width: selected ? 18 : 0,
                  color: colors.accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
