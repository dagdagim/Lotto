import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/widgets/auction_card.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_motion_widgets.dart';
import '../../../../core/widgets/nati_product_image.dart';
import '../../../../core/widgets/nati_section_header.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../bidding/domain/models/bid_entry.dart';
import '../../../bidding/presentation/providers/bidding_providers.dart';
import '../../../notifications/presentation/providers/notifications_providers.dart';
import '../../../winners/presentation/providers/winners_providers.dart';
import '../../domain/models/auction.dart';
import '../providers/auction_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greetingPrefix() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final auctionsAsync = ref.watch(auctionsProvider);
    final bidsAsync = ref.watch(myBidsProvider);
    final winnersAsync = ref.watch(winnersProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final firstName = auth.user?.firstName ?? 'Guest';
    final bids = bidsAsync.valueOrNull ?? const <BidEntry>[];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);
            final contentWidth =
                math.min(constraints.maxWidth, maxWidth) - horizontalPad * 2;

            return RefreshIndicator(
              color: colors.accent,
              onRefresh: () async {
                await ref.read(auctionsProvider.notifier).refresh();
                await ref.read(myBidsProvider.notifier).refresh();
                ref.invalidate(winnersProvider);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: NatiSpacing.md,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HomeHeader(
                          greeting: _greetingPrefix(),
                          name: firstName,
                          unreadCount: unreadCount,
                          onNotificationsTap: () =>
                              context.push('/notifications'),
                        ),
                        const SizedBox(height: NatiSpacing.lg),
                        _SearchTrigger(onTap: () => context.go('/auctions')),
                        const SizedBox(height: NatiSpacing.xl),
                        auctionsAsync.when(
                          loading: () => const NatiAuctionCardSkeleton(),
                          error: (_, __) => NatiEmptyState.error(
                            message: 'Unable to load live auctions.',
                            onRetry: () =>
                                ref.read(auctionsProvider.notifier).refresh(),
                          ),
                          data: (auctions) => _AuctionSections(
                            auctions: auctions,
                            bids: bids,
                            contentWidth: contentWidth,
                          ),
                        ),
                        const SizedBox(height: NatiSpacing.xl),
                        NatiSectionHeader(
                          title: 'Recent winners',
                          actionLabel: 'All',
                          onAction: () => context.push('/winners'),
                        ),
                        const SizedBox(height: NatiSpacing.sm),
                        winnersAsync.when(
                          loading: () => const NatiSkeletonBox(height: 88),
                          error: (_, __) => NatiEmptyState.error(
                            message: 'Unable to load winners.',
                            onRetry: () => ref.invalidate(winnersProvider),
                          ),
                          data: (winners) => NatiCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (final (i, winner)
                                    in winners.take(2).indexed) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                      color: colors.border,
                                    ),
                                  InkWell(
                                    onTap: () => context.push('/winners'),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 56,
                                            child: NatiProductImage(
                                              assetOrUrl: winner.productImage,
                                              semanticLabel:
                                                  winner.productTitle,
                                              aspectRatio: 1,
                                              borderRadius: NatiRadii.borderSm,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  winner.productTitle,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.titleMedium,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  winner.publicWinnerLine,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.bodyMedium
                                                      ?.copyWith(fontSize: 13),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                'WON AT',
                                                style: NatiTypography.eyebrow(
                                                  color: colors.textTertiary,
                                                  fontSize: 9.5,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                winner
                                                    .winningBid
                                                    .formattedWithCurrency,
                                                style: NatiTypography.tabular(
                                                  textTheme.titleMedium!
                                                      .copyWith(
                                                        color: colors.amberText,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: NatiSpacing.xl),
                        _HowItWorks(onTap: () => context.push('/support')),
                        const SizedBox(height: NatiSpacing.lg),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Super Bid, Live, Flash, My bids and Fresh drops — everything that depends
/// on the auctions list.
class _AuctionSections extends ConsumerWidget {
  const _AuctionSections({
    required this.auctions,
    required this.bids,
    required this.contentWidth,
  });

  final List<Auction> auctions;
  final List<BidEntry> bids;
  final double contentWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    // One Super Bid at a time: the next queued lot is published when this
    // one finishes.
    final liveSupers =
        auctions.where((a) => a.isSuper && a.isAcceptingBids).toList()
          ..sort((a, b) => a.closesAt.compareTo(b.closesAt));
    final superAuction = liveSupers.isEmpty ? null : liveSupers.first;

    final live =
        auctions
            .where((a) => a.status == AuctionStatus.live && !a.isSuper)
            .toList()
          ..sort((a, b) {
            if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
            return a.closesAt.compareTo(b.closesAt);
          });
    final flashAuctions = auctions.where((a) => a.isFlash).toList()
      ..sort((a, b) {
        if (a.isAdminFlash != b.isAdminFlash) return a.isAdminFlash ? -1 : 1;
        return a.closesAt.compareTo(b.closesAt);
      });
    final newlyAdded = auctions.where((a) => a.isNew).toList();
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (superAuction != null) ...[
          const NatiSectionHeader(
            title: 'Super Bid',
            tag: 'Headline lot',
            tagIcon: LucideIcons.crown,
          ),
          const SizedBox(height: NatiSpacing.sm),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SuperBidShowcaseCard(
                auction: superAuction,
                heroTag: 'super-auction-${superAuction.id}',
                onTap: () => context.push(
                  '/auctions/${superAuction.id}?hero=super-auction-${superAuction.id}',
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  LucideIcons.hourglass,
                  size: 13,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'One Super Bid runs at a time. When it closes, the next lot takes its place.',
                  style: textTheme.bodyMedium?.copyWith(
                    fontSize: 12.5,
                    color: colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: NatiSpacing.xl),
        ],
        NatiSectionHeader(
          title: 'Live right now',
          actionLabel: 'See all',
          onAction: () => context.go('/auctions'),
        ),
        const SizedBox(height: NatiSpacing.sm),
        if (live.isNotEmpty)
          _PeekCarousel(
            itemCount: live.length,
            maxWidth: contentWidth,
            targetCardWidth: 330,
            heightForCardWidth: (w) => w * 0.78 + 168 + (textScale - 1.0) * 80,
            itemBuilder: (context, i) => LiveShowcaseAuctionCard(
              auction: live[i],
              heroTag: 'home-auction-${live[i].id}',
              onTap: () => context.push(
                '/auctions/${live[i].id}?hero=home-auction-${live[i].id}',
              ),
            ),
          ),
        if (flashAuctions.isNotEmpty) ...[
          const SizedBox(height: NatiSpacing.xl),
          NatiSectionHeader(
            title: 'Flash',
            tag: '≤ 2 days',
            tagIcon: LucideIcons.zap,
            actionLabel: 'See all',
            onAction: () {
              ref
                  .read(auctionFilterProvider.notifier)
                  .state = const AuctionFilterState(
                flashOnly: true,
                sortBy: AuctionSortOption.endingSoon,
              );
              context.go('/auctions');
            },
          ),
          const SizedBox(height: NatiSpacing.sm),
          _PeekCarousel(
            itemCount: flashAuctions.length,
            maxWidth: contentWidth,
            targetCardWidth: 300,
            heightForCardWidth: (w) => w * 0.80 + 156 + (textScale - 1.0) * 72,
            itemBuilder: (context, i) => FlashShowcaseAuctionCard(
              auction: flashAuctions[i],
              heroTag: 'flash-auction-${flashAuctions[i].id}',
              onTap: () => context.push(
                '/auctions/${flashAuctions[i].id}?hero=flash-auction-${flashAuctions[i].id}',
              ),
            ),
          ),
        ],
        const SizedBox(height: NatiSpacing.xl),
        NatiSectionHeader(
          title: 'My bids',
          actionLabel: 'See all',
          onAction: () => context.go('/my-bids'),
        ),
        const SizedBox(height: NatiSpacing.sm),
        if (bids.isEmpty)
          NatiCard(
            onTap: () => context.go('/auctions'),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(LucideIcons.ticket, size: 20, color: colors.accentText),
                const SizedBox(width: NatiSpacing.sm),
                Expanded(
                  child: Text(
                    'No active bids yet. Tap to browse live lots.',
                    style: textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          )
        else
          NatiCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < math.min(2, bids.length); i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: colors.border,
                    ),
                  NatiAppearMotion(
                    delay: Duration(milliseconds: 60 * i),
                    child: _HomeLatestBidRow(
                      bid: bids[i],
                      onTap: () => context.go('/my-bids'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (newlyAdded.isNotEmpty) ...[
          const SizedBox(height: NatiSpacing.xl),
          NatiSectionHeader(
            title: 'Fresh drops',
            actionLabel: 'Catalogue',
            onAction: () {
              ref.read(auctionFilterProvider.notifier).state =
                  const AuctionFilterState(sortBy: AuctionSortOption.newest);
              context.go('/auctions');
            },
          ),
          const SizedBox(height: NatiSpacing.sm),
          _ShowcaseGrid(
            auctions: newlyAdded.take(4).toList(),
            availableWidth: contentWidth,
            onTapAuction: (a) =>
                context.push('/auctions/${a.id}?hero=home-auction-${a.id}'),
          ),
        ],
      ],
    );
  }
}

/// Horizontal pager that shows the next card peeking in from the right.
/// Neighbouring cards ease down slightly in scale; no 3D tilt.
class _PeekCarousel extends StatefulWidget {
  const _PeekCarousel({
    required this.itemCount,
    required this.maxWidth,
    required this.targetCardWidth,
    required this.heightForCardWidth,
    required this.itemBuilder,
  });

  final int itemCount;
  final double maxWidth;
  final double targetCardWidth;
  final double Function(double cardWidth) heightForCardWidth;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_PeekCarousel> createState() => _PeekCarouselState();
}

class _PeekCarouselState extends State<_PeekCarousel> {
  late PageController _controller;
  late double _fraction;

  double _computeFraction() {
    if (widget.itemCount == 1) return 1.0;
    return (widget.targetCardWidth / widget.maxWidth)
        .clamp(0.42, 0.86)
        .toDouble();
  }

  @override
  void initState() {
    super.initState();
    _fraction = _computeFraction();
    _controller = PageController(viewportFraction: _fraction);
  }

  @override
  void didUpdateWidget(covariant _PeekCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _computeFraction();
    if ((next - _fraction).abs() > 0.02) {
      _fraction = next;
      _controller.dispose();
      _controller = PageController(viewportFraction: _fraction);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = 12.0;
    final cardWidth = widget.maxWidth * _fraction - gap;
    final reduceMotion = NatiMotion.isReducedMotion(context);

    return SizedBox(
      height: widget.heightForCardWidth(cardWidth),
      child: PageView.builder(
        key: ValueKey(_fraction),
        controller: _controller,
        padEnds: false,
        clipBehavior: Clip.none,
        itemCount: widget.itemCount,
        itemBuilder: (context, index) {
          final card = Padding(
            padding: const EdgeInsets.only(right: gap, bottom: 8),
            child: widget.itemBuilder(context, index),
          );
          if (reduceMotion) return card;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              var delta = 0.0;
              if (_controller.hasClients &&
                  _controller.position.haveDimensions) {
                delta = ((_controller.page ?? 0) - index).clamp(-1.0, 1.0);
              }
              return Transform.scale(
                scale: 1.0 - delta.abs() * 0.035,
                alignment: Alignment.bottomCenter,
                child: child,
              );
            },
            child: card,
          );
        },
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.name,
    required this.unreadCount,
    required this.onNotificationsTap,
  });

  final String greeting;
  final String name;
  final int unreadCount;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final today = DateFormat('EEEE  ·  d MMMM').format(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                today.toUpperCase(),
                style: NatiTypography.eyebrow(color: colors.textTertiary),
              ),
            ),
            Semantics(
              button: true,
              label: unreadCount > 0
                  ? 'Notifications, $unreadCount unread'
                  : 'Notifications',
              excludeSemantics: true,
              child: Material(
                color: colors.surface,
                shape: CircleBorder(side: BorderSide(color: colors.border)),
                child: InkWell(
                  onTap: onNotificationsTap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          LucideIcons.bell,
                          size: NatiIconSizes.md,
                          color: colors.textPrimary,
                        ),
                        if (unreadCount > 0)
                          Positioned(
                            top: 11,
                            right: 12,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colors.accent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.surface,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '$greeting,\n'),
              TextSpan(
                text: '$name.',
                style: NatiTypography.serif(
                  fontSize: 42,
                  color: colors.accentText,
                  italic: true,
                ),
              ),
            ],
          ),
          style: NatiTypography.serif(
            fontSize: 42,
            color: colors.textPrimary,
            height: 1.0,
            letterSpacing: -0.8,
          ),
        ),
      ],
    );
  }
}

class _SearchTrigger extends StatelessWidget {
  const _SearchTrigger({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: 'Search auctions',
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: NatiRadii.borderMd,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const RoundedRectangleBorder(
            borderRadius: NatiRadii.borderMd,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  LucideIcons.search,
                  size: NatiIconSizes.sm,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search lots, brands, lot numbers',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                Container(width: 1, height: 18, color: colors.border),
                const SizedBox(width: 12),
                Icon(
                  LucideIcons.slidersHorizontal,
                  size: NatiIconSizes.sm,
                  color: colors.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Numbered three-step explainer of the lowest-unique-bid rules.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    const steps = [
      ('Buy a ticket', 'Price shown on each prize'),
      ('Pick a bid', 'Any amount 0.01–99.99'),
      ('Lowest unique wins', 'No one else chose it'),
    ];

    return Semantics(
      button: true,
      label:
          'How it works: buy a ticket at the price shown on the prize, pick a bid from 0.01 to 99.99, the lowest unique bid wins. Opens help.',
      excludeSemantics: true,
      child: Material(
        color: colors.inkDark,
        borderRadius: NatiRadii.borderLg,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'How it works',
                        style: NatiTypography.serif(
                          fontSize: 24,
                          color: colors.onInkDark,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.arrowUpRight,
                      size: 18,
                      color: colors.onInkDark.withValues(alpha: 0.7),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        if (i > 0)
                          Container(
                            width: 1,
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            color: colors.onInkDark.withValues(alpha: 0.12),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '0${i + 1}',
                                style: NatiTypography.serif(
                                  fontSize: 22,
                                  color: colors.accent,
                                  italic: true,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                steps[i].$1,
                                style: textTheme.labelLarge?.copyWith(
                                  color: colors.onInkDark,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                steps[i].$2,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.onInkDark.withValues(
                                    alpha: 0.6,
                                  ),
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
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

class _HomeLatestBidRow extends StatelessWidget {
  const _HomeLatestBidRow({required this.bid, required this.onTap});

  final BidEntry bid;
  final VoidCallback onTap;

  NatiBadgeTone _toneFor(BidStatus status) => switch (status) {
    BidStatus.currentlyUnique => NatiBadgeTone.success,
    BidStatus.duplicate => NatiBadgeTone.danger,
    BidStatus.won => NatiBadgeTone.success,
    BidStatus.notWon => NatiBadgeTone.neutral,
    BidStatus.closedNoWinner => NatiBadgeTone.warning,
  };

  IconData _iconFor(BidStatus status) => switch (status) {
    BidStatus.currentlyUnique => LucideIcons.circleCheck,
    BidStatus.duplicate => LucideIcons.copy,
    BidStatus.won => LucideIcons.trophy,
    BidStatus.notWon => LucideIcons.circleX,
    BidStatus.closedNoWinner => LucideIcons.info,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            SizedBox(
              width: 60,
              child: NatiProductImage(
                assetOrUrl: bid.auctionImage,
                semanticLabel: bid.auctionTitle,
                aspectRatio: 1,
                borderRadius: NatiRadii.borderSm,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bid.auctionTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  NatiStatusBadge(
                    label: bid.status.badgeLabel,
                    tone: _toneFor(bid.status),
                    icon: _iconFor(bid.status),
                    compact: true,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  bid.amount.formattedWithCurrency,
                  style: NatiTypography.tabular(
                    textTheme.titleMedium!.copyWith(
                      fontSize: 17,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                // Once the prize is settled, its winning number replaces the
                // ticket reference.
                Text(
                  switch (bid.winningAmount) {
                    final win? => 'Winning ${win.formattedWithCurrency}',
                    _ => bid.ticketReference,
                  },
                  style: NatiTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      fontSize: 11,
                      color: bid.winningAmount != null
                          ? colors.successText
                          : colors.textTertiary,
                      fontWeight: bid.winningAmount != null
                          ? FontWeight.w700
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShowcaseGrid extends StatelessWidget {
  const _ShowcaseGrid({
    required this.auctions,
    required this.availableWidth,
    required this.onTapAuction,
  });

  final List<Auction> auctions;
  final double availableWidth;
  final ValueChanged<Auction> onTapAuction;

  @override
  Widget build(BuildContext context) {
    final columns = NatiSpacing.catalogGridColumns(availableWidth);
    final rows = <Widget>[];
    for (var i = 0; i < auctions.length; i += columns) {
      final slice = auctions.skip(i).take(columns).toList();
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < columns; j++) ...[
                Expanded(
                  child: j < slice.length
                      ? AuctionCard(
                          auction: slice[j],
                          compact: columns >= 2,
                          onTap: () => onTapAuction(slice[j]),
                        )
                      : const SizedBox.shrink(),
                ),
                if (j < columns - 1) const SizedBox(width: NatiSpacing.sm),
              ],
            ],
          ),
        ),
      );
      if (i + columns < auctions.length) {
        rows.add(const SizedBox(height: NatiSpacing.sm));
      }
    }
    return Column(children: rows);
  }
}
