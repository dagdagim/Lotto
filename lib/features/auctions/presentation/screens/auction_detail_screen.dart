import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/auction_rules.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_countdown_pill.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_motion_widgets.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../../../core/widgets/nati_logo_loader.dart';
import '../../../bidding/domain/models/bid_entry.dart';
import '../../../bidding/presentation/providers/bidding_providers.dart';
import '../../../bidding/presentation/widgets/free_ticket_progress.dart';
import '../../../bidding/presentation/widgets/winning_number_strip.dart';
import '../../domain/models/auction.dart';
import '../providers/auction_providers.dart';

class AuctionDetailScreen extends ConsumerStatefulWidget {
  const AuctionDetailScreen({super.key, required this.auctionId, this.heroTag});

  final String auctionId;
  final String? heroTag;

  @override
  ConsumerState<AuctionDetailScreen> createState() =>
      _AuctionDetailScreenState();
}

class _AuctionDetailScreenState extends ConsumerState<AuctionDetailScreen> {
  int _galleryIndex = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final auctionAsync = ref.watch(auctionByIdProvider(widget.auctionId));

    // The catalogue refreshes every 15 s: keep the page on screen meanwhile.
    return auctionAsync.when(
      skipLoadingOnReload: true,
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const NatiPageLoader(message: 'Loading prize…'),
      ),
      error: (_, __) => Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(NatiSpacing.md),
          child: NatiEmptyState.error(
            message: 'Unable to load this auction.',
            onRetry: () => ref.read(auctionsProvider.notifier).refresh(),
          ),
        ),
      ),
      data: (auction) {
        if (auction == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Padding(
              padding: const EdgeInsets.all(NatiSpacing.md),
              child: NatiEmptyState(
                icon: LucideIcons.packageX,
                title: 'Auction not found',
                message: 'This item may have closed.',
                actionLabel: 'Browse Auctions',
                onAction: () => context.go('/auctions'),
              ),
            ),
          );
        }

        final safeIdx = _galleryIndex.clamp(0, auction.imageAssets.length - 1);

        return Scaffold(
          bottomNavigationBar: _BottomActionBar(auction: auction),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPad = NatiSpacing.pageHorizontalPadding(
                constraints.maxWidth,
              );
              final maxWidth = NatiSpacing.maxContentWidth(
                constraints.maxWidth,
              );

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 3D Interactive Floating Product Stage
                    Stack(
                      children: [
                        Nati3DProductStage(
                          imageAssetOrUrl: auction.imageAssets[safeIdx],
                          semanticLabel: auction.title,
                          heroTag: safeIdx == 0 ? widget.heroTag : null,
                          height: 320,
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontalPad,
                                vertical: NatiSpacing.xs,
                              ),
                              child: Row(
                                children: [
                                  _HeroCircleButton(
                                    icon: LucideIcons.arrowLeft,
                                    tooltip: 'Back',
                                    onTap: () => Navigator.of(context).pop(),
                                  ),
                                  const Spacer(),
                                  _HeroCircleButton(
                                    icon: LucideIcons.circleHelp,
                                    tooltip: 'Rules & Support',
                                    onTap: () => context.push('/support'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (auction.imageAssets.length > 1)
                          Positioned(
                            top: 64,
                            right: horizontalPad,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: colors.surface.withValues(alpha: 0.92),
                                borderRadius: NatiRadii.borderPill,
                                border: Border.all(color: colors.border),
                              ),
                              child: Column(
                                children: List.generate(
                                  auction.imageAssets.length,
                                  (i) {
                                    final active = i == safeIdx;
                                    return InkWell(
                                      onTap: () =>
                                          setState(() => _galleryIndex = i),
                                      customBorder: const CircleBorder(),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: AnimatedContainer(
                                          duration: NatiMotion.fast,
                                          width: 8,
                                          height: active ? 18 : 8,
                                          decoration: BoxDecoration(
                                            color: active
                                                ? colors.accent
                                                : colors.borderStrong,
                                            borderRadius: NatiRadii.borderPill,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Clean Floating Details Surface
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        border: Border(top: BorderSide(color: colors.border)),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxWidth > 820 ? 820 : maxWidth,
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPad,
                              NatiSpacing.lg,
                              horizontalPad,
                              NatiSpacing.xl,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          NatiStatusBadge(
                                            label: auction.categoryLabel,
                                            tone: NatiBadgeTone.cobalt,
                                            icon: LucideIcons.tag,
                                            compact: true,
                                          ),
                                          if (auction.isSuper)
                                            const NatiStatusBadge(
                                              label: 'BEST • SUPER BID',
                                              tone: NatiBadgeTone.warning,
                                              icon: LucideIcons.crown,
                                              compact: true,
                                            ),
                                          if (auction.isFlash)
                                            NatiStatusBadge(
                                              label: auction.isAdminFlash
                                                  ? 'FLASH DROP'
                                                  : 'FLASH ≤ 2D',
                                              tone: NatiBadgeTone.warning,
                                              icon: LucideIcons.zap,
                                              compact: true,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    NatiCountdownPill(
                                      closesAt: auction.closesAt,
                                      upcomingOpensAt:
                                          auction.status ==
                                              AuctionStatus.upcoming
                                          ? auction.opensAt
                                          : null,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: NatiSpacing.sm),
                                Text(
                                  auction.title,
                                  style: textTheme.headlineMedium?.copyWith(
                                    fontSize: 25,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Retail value ${EtbFormatter.formatWholeEtb(auction.retailValueEtb)} • ${auction.lotCode}',
                                  style: textTheme.bodyMedium,
                                ),
                                const SizedBox(height: NatiSpacing.md),
                                _KeyStatsStrip(auction: auction),
                                _YourBidsCard(auctionId: auction.id),
                                const SizedBox(height: NatiSpacing.md),
                                NatiCard(
                                  elevated: false,
                                  backgroundColor: colors.accentTint,
                                  borderColor: colors.accent.withValues(
                                    alpha: 0.2,
                                  ),
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.eyeOff,
                                        size: 18,
                                        color: colors.onAccentTint,
                                      ),
                                      const SizedBox(width: NatiSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Sealed Bid Integrity',
                                              style: textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontSize: 13.5,
                                                    color: colors.onAccentTint,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Uniqueness stays hidden until your ${auction.ticketPriceEtb} ETB payment verifies.',
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: colors.onAccentTint,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: NatiSpacing.md),
                                Text(
                                  auction.description,
                                  style: textTheme.bodyLarge,
                                ),
                                const SizedBox(height: NatiSpacing.md),
                                NatiCard(
                                  elevated: false,
                                  backgroundColor: colors.background,
                                  padding: EdgeInsets.zero,
                                  child: ExpansionTile(
                                    initiallyExpanded: true,
                                    shape: const Border(),
                                    trailing: Icon(
                                      LucideIcons.chevronDown,
                                      size: 18,
                                      color: colors.textSecondary,
                                    ),
                                    title: Text(
                                      'Specifications',
                                      style: textTheme.titleMedium,
                                    ),
                                    childrenPadding: const EdgeInsets.fromLTRB(
                                      NatiSpacing.md,
                                      0,
                                      NatiSpacing.md,
                                      NatiSpacing.md,
                                    ),
                                    children: [
                                      _SpecRow(
                                        label: 'Condition',
                                        value: auction.condition,
                                      ),
                                      _SpecRow(
                                        label: 'Warranty',
                                        value: auction.warrantySummary,
                                      ),
                                      ...auction.specs.map(
                                        (spec) => _SpecRow(
                                          label: spec.label,
                                          value: spec.value,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: NatiSpacing.sm),
                                NatiCard(
                                  elevated: false,
                                  backgroundColor: colors.background,
                                  padding: EdgeInsets.zero,
                                  child: ExpansionTile(
                                    shape: const Border(),
                                    trailing: Icon(
                                      LucideIcons.chevronDown,
                                      size: 18,
                                      color: colors.textSecondary,
                                    ),
                                    title: Text(
                                      'Auction Rules',
                                      style: textTheme.titleMedium,
                                    ),
                                    childrenPadding: const EdgeInsets.fromLTRB(
                                      NatiSpacing.md,
                                      0,
                                      NatiSpacing.md,
                                      NatiSpacing.md,
                                    ),
                                    children: [
                                      _RuleItem(
                                        'One ${auction.ticketPriceEtb} ETB ticket submits one sealed bid (0.01–99.99 ETB).',
                                      ),
                                      const _RuleItem(
                                        'Multiple bids are allowed per auction with separate tickets.',
                                      ),
                                      _RuleItem(
                                        'Uniqueness can change to Duplicate until auction closes.',
                                      ),
                                      _RuleItem(
                                        'Lowest single accepted bid wins upon closure.',
                                      ),
                                    ],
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
              );
            },
          ),
        );
      },
    );
  }
}

class _HeroCircleButton extends StatelessWidget {
  const _HeroCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    return Semantics(
      button: true,
      label: tooltip,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
        child: Material(
          color: colors.surface.withValues(alpha: 0.92),
          shape: CircleBorder(side: BorderSide(color: colors.border)),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(icon, size: 20, color: colors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyStatsStrip extends StatefulWidget {
  const _KeyStatsStrip({required this.auction});

  final Auction auction;

  @override
  State<_KeyStatsStrip> createState() => _KeyStatsStripState();
}

class _KeyStatsStripState extends State<_KeyStatsStrip> {
  Timer? _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final remaining = widget.auction.closesAt.difference(_now);

    return NatiCard(
      elevated: false,
      backgroundColor: colors.background,
      padding: const EdgeInsets.symmetric(
        horizontal: NatiSpacing.sm,
        vertical: NatiSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatCell(
              value:
                  '${AuctionRules.minBidDisplay}–${AuctionRules.maxBidDisplay}',
              label: 'Range (ETB)',
            ),
          ),
          Container(width: 1, height: 32, color: colors.border),
          Expanded(
            child: _StatCell(
              value: EtbFormatter.formatCountdown(
                remaining.isNegative ? Duration.zero : remaining,
              ),
              label: 'Remaining',
              highlight: true,
            ),
          ),
          Container(width: 1, height: 32, color: colors.border),
          Expanded(
            child: _StatCell(
              value: '${widget.auction.aggregateStats.totalTicketsIssued}',
              label: widget.auction.aggregateStats.isDemoEstimate
                  ? 'Demo Entries'
                  : 'Entries',
              subColor: textTheme.labelSmall?.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.value,
    required this.label,
    this.highlight = false,
    this.subColor,
  });

  final String value;
  final String label;
  final bool highlight;
  final Color? subColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: NatiTypography.tabular(
            textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.w700,
              color: highlight ? colors.accentText : colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: subColor ?? colors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: NatiSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: textTheme.bodyMedium)),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleItem extends StatelessWidget {
  const _RuleItem(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: NatiSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(LucideIcons.check, size: 14, color: colors.successText),
          ),
          const SizedBox(width: NatiSpacing.xs),
          Expanded(child: Text(text, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.auction});

  final Auction auction;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NatiSpacing.md,
            vertical: NatiSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TICKET',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      '${auction.ticketPriceEtb}.00 ETB',
                      style: NatiTypography.tabular(textTheme.titleLarge!),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NatiSpacing.md),
              Expanded(
                flex: 2,
                child: NatiButton(
                  label: auction.isAcceptingBids
                      ? 'Choose Bid & Pay'
                      : auction.status == AuctionStatus.upcoming
                      ? 'Opens Soon'
                      : 'Closed',
                  icon: auction.isAcceptingBids
                      ? LucideIcons.ticket
                      : LucideIcons.lock,
                  onPressed: auction.isAcceptingBids
                      ? () => context.push('/auctions/${auction.id}/bid')
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The member's own tickets on this prize, with their live uniqueness.
class _YourBidsCard extends ConsumerWidget {
  const _YourBidsCard({required this.auctionId});

  final String auctionId;

  static NatiBadgeTone _tone(BidStatus status) => switch (status) {
    BidStatus.currentlyUnique => NatiBadgeTone.success,
    BidStatus.duplicate => NatiBadgeTone.danger,
    BidStatus.won => NatiBadgeTone.success,
    BidStatus.notWon => NatiBadgeTone.neutral,
    BidStatus.closedNoWinner => NatiBadgeTone.warning,
  };

  static IconData _icon(BidStatus status) => switch (status) {
    BidStatus.currentlyUnique => LucideIcons.circleCheck,
    BidStatus.duplicate => LucideIcons.copy,
    BidStatus.won => LucideIcons.trophy,
    BidStatus.notWon => LucideIcons.circleX,
    BidStatus.closedNoWinner => LucideIcons.info,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final all = ref.watch(myBidsProvider).valueOrNull;
    // Not signed in or not loaded yet: nothing to show.
    if (all == null) return const SizedBox.shrink();
    final bids = all.where((b) => b.auctionId == auctionId).toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    if (bids.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: NatiSpacing.md),
        child: FreeTicketProgress(owned: 0),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: NatiSpacing.md),
      child: NatiCard(
        elevated: false,
        backgroundColor: colors.background,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.ticket, size: 18, color: colors.textPrimary),
                const SizedBox(width: NatiSpacing.xs),
                Expanded(
                  child: Text(
                    bids.length == 1
                        ? 'Your bid on this prize'
                        : 'Your ${bids.length} bids on this prize',
                    style: textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/my-bids'),
                  child: const Text('All bids'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (bids.first.isSettled)
              WinningNumberStrip(
                bid: bids.firstWhere(
                  (b) => b.status == BidStatus.won,
                  orElse: () => bids.first,
                ),
              )
            else
              FreeTicketProgress(owned: bids.length),
            const SizedBox(height: 10),
            for (final (i, bid) in bids.indexed) ...[
              if (i > 0) Divider(height: 18, color: colors.border),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bid.amount.formattedWithCurrency,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Ticket ${bid.ticketReference}',
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                            if (bid.isFree) ...[
                              const SizedBox(width: 6),
                              const FreeTicketChip(),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  NatiStatusBadge(
                    label: bid.status.badgeLabel,
                    tone: _tone(bid.status),
                    icon: _icon(bid.status),
                    compact: true,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
