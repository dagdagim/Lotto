import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_bottom_sheet.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_motion_widgets.dart';
import '../../../../core/widgets/nati_product_image.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../domain/models/bid_entry.dart';
import '../providers/bidding_providers.dart';
import '../widgets/free_ticket_progress.dart';
import '../widgets/winning_number_strip.dart';

class MyBidsScreen extends ConsumerWidget {
  const MyBidsScreen({super.key});

  void _openReceiptSheet(BuildContext context, BidEntry bid) {
    showNatiBottomSheet<void>(
      context: context,
      title: 'Payment Receipt & Ticket',
      subtitle: bid.auctionTitle,
      builder: (sheetCtx) {
        final textTheme = Theme.of(sheetCtx).textTheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SheetDetailRow(
              label: 'Ticket Reference',
              value: bid.ticketReference,
            ),
            _SheetDetailRow(label: 'Receipt ID', value: bid.receiptId),
            _SheetDetailRow(
              label: 'Submitted Bid',
              value: bid.amount.formattedWithCurrency,
            ),
            _SheetDetailRow(
              label: 'Ticket Fee Paid',
              value: bid.isFree
                  ? 'FREE (every 10th ticket)'
                  : '${bid.ticketPriceEtb}.00 ETB (${bid.paymentMethodLabel})',
            ),
            _SheetDetailRow(
              label: 'Accepted At',
              value: EtbFormatter.formatDateTime(bid.submittedAt),
            ),
            _SheetDetailRow(
              label: 'Current Status',
              value: bid.status.badgeLabel,
            ),
            const SizedBox(height: NatiSpacing.md),
            Text(
              'Reminder: Uniqueness can change until the auction closes. Winner calculation runs after closure and payment finalization.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: NatiSpacing.md),
            NatiButton(
              label: 'Inspect Auction Lot',
              variant: NatiButtonVariant.outline,
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                context.push('/auctions/${bid.auctionId}');
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final filter = ref.watch(myBidsFilterProvider);
    final bidsAsync = ref.watch(filteredMyBidsProvider);
    final allBids = ref.watch(myBidsProvider).valueOrNull ?? const <BidEntry>[];
    final config = ref.watch(appConfigProvider);

    final activeCount = allBids.where((b) => b.status.isActive).length;
    final duplicateCount = allBids
        .where((b) => b.status == BidStatus.duplicate)
        .length;
    final uniqueCount = allBids
        .where((b) => b.status == BidStatus.currentlyUnique)
        .length;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return RefreshIndicator(
              onRefresh: () => ref.read(myBidsProvider.notifier).refresh(),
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
                              Text('My Bids', style: textTheme.displayLarge),
                              const SizedBox(height: NatiSpacing.md),
                              // Editorial 3-column summary ledger strip
                              NatiCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NatiSpacing.sm,
                                  vertical: NatiSpacing.md,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _LedgerKpi(
                                        count: activeCount,
                                        label: 'Active',
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 36,
                                      color: colors.border,
                                    ),
                                    Expanded(
                                      child: _LedgerKpi(
                                        count: duplicateCount,
                                        label: 'Duplicate',
                                        color: colors.dangerText,
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 36,
                                      color: colors.border,
                                    ),
                                    Expanded(
                                      child: _LedgerKpi(
                                        count: uniqueCount,
                                        label: 'Unique',
                                        color: colors.successText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: MyBidsFilter.values.map((f) {
                                    final selected = filter == f;
                                    final isDark =
                                        Theme.of(context).brightness ==
                                        Brightness.dark;
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        right: NatiSpacing.xs,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 42,
                                        ),
                                        child: Material(
                                          color: selected
                                              ? (isDark
                                                    ? colors.textPrimary
                                                    : colors.inkDark)
                                              : colors.surface,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: NatiRadii.borderPill,
                                            side: selected
                                                ? BorderSide.none
                                                : BorderSide(
                                                    color: colors.border,
                                                  ),
                                          ),
                                          child: InkWell(
                                            onTap: () =>
                                                ref
                                                        .read(
                                                          myBidsFilterProvider
                                                              .notifier,
                                                        )
                                                        .state =
                                                    f,
                                            borderRadius: NatiRadii.borderPill,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 10,
                                                  ),
                                              child: Text(
                                                f.label,
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                      fontSize: 13,
                                                      color: selected
                                                          ? (isDark
                                                                ? colors
                                                                      .background
                                                                : Colors.white)
                                                          : colors.textPrimary,
                                                      fontWeight: selected
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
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
                      NatiSpacing.xl,
                    ),
                    sliver: bidsAsync.when(
                      loading: () => SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: const NatiAuctionCardSkeleton(),
                          ),
                        ),
                      ),
                      error: (_, __) => SliverToBoxAdapter(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: NatiEmptyState.error(
                              message: 'Could not load your bids right now.',
                              onRetry: () =>
                                  ref.read(myBidsProvider.notifier).refresh(),
                            ),
                          ),
                        ),
                      ),
                      data: (bids) {
                        if (bids.isEmpty) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: maxWidth),
                                child: NatiEmptyState(
                                  icon: LucideIcons.ticket,
                                  title: filter == MyBidsFilter.all
                                      ? 'No bids submitted yet'
                                      : 'No bids in "${filter.label}"',
                                  message: filter == MyBidsFilter.all
                                      ? 'Pick a live auction, choose an amount between 0.01 and 99.99 ETB, and submit your first entry ticket.'
                                      : 'Switch filters or place a new entry ticket on a live auction.',
                                  actionLabel: filter == MyBidsFilter.all
                                      ? 'Browse Live Auctions'
                                      : 'Show All Bids',
                                  onAction: () {
                                    if (filter == MyBidsFilter.all) {
                                      context.go('/auctions');
                                    } else {
                                      ref
                                          .read(myBidsFilterProvider.notifier)
                                          .state = MyBidsFilter
                                          .all;
                                    }
                                  },
                                ),
                              ),
                            ),
                          );
                        }

                        return SliverList.separated(
                          itemCount: bids.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: NatiSpacing.sm),
                          itemBuilder: (context, index) {
                            final bid = bids[index];
                            return Center(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: maxWidth),
                                child: NatiAppearMotion(
                                  delay: Duration(
                                    milliseconds: (index * 50).clamp(0, 200),
                                  ),
                                  child: _BidHistoryCard(
                                    bid: bid,
                                    showDemoDuplicateTrigger:
                                        config.useDemoData &&
                                        bid.status == BidStatus.currentlyUnique,
                                    onOpenReceipt: () =>
                                        _openReceiptSheet(context, bid),
                                    onOpenAuction: () => context.push(
                                      '/auctions/${bid.auctionId}',
                                    ),
                                    onSimulateDuplicate: () async {
                                      final updated = await ref
                                          .read(myBidsProvider.notifier)
                                          .simulateDuplicateAlert(bid.id);
                                      if (updated != null && context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Alert: ${updated.amount.formattedWithCurrency} on ${updated.auctionTitle} is now DUPLICATE.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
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

class _LedgerKpi extends StatelessWidget {
  const _LedgerKpi({
    required this.count,
    required this.label,
    required this.color,
  });

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          '$count',
          style: NatiTypography.tabular(
            textTheme.titleLarge!.copyWith(fontSize: 22, color: color),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

class _BidHistoryCard extends StatelessWidget {
  const _BidHistoryCard({
    required this.bid,
    required this.showDemoDuplicateTrigger,
    required this.onOpenReceipt,
    required this.onOpenAuction,
    required this.onSimulateDuplicate,
  });

  final BidEntry bid;
  final bool showDemoDuplicateTrigger;
  final VoidCallback onOpenReceipt;
  final VoidCallback onOpenAuction;
  final VoidCallback onSimulateDuplicate;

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

    final isWinner = bid.status == BidStatus.won;

    return NatiCard(
      padding: const EdgeInsets.all(18),
      borderRadius: NatiRadii.borderLg,
      borderColor: isWinner ? colors.success : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                child: NatiProductImage(
                  assetOrUrl: bid.auctionImage,
                  semanticLabel: bid.auctionTitle,
                  aspectRatio: 1,
                  borderRadius: NatiRadii.borderMd,
                ),
              ),
              const SizedBox(width: NatiSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bid.auctionTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open auction lot',
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            LucideIcons.arrowUpRight,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          onPressed: onOpenAuction,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: NatiSpacing.xs,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        NatiStatusBadge(
                          label: bid.status.badgeLabel,
                          tone: _toneFor(bid.status),
                          icon: _iconFor(bid.status),
                          compact: true,
                        ),
                        if (bid.isFree) const FreeTicketChip(),
                        Text(
                          bid.status.isActive ? '• Live' : '• Closed',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bid.wasPreviouslyUnique && bid.status == BidStatus.duplicate) ...[
            const SizedBox(height: NatiSpacing.xs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.dangerTint,
                borderRadius: NatiRadii.borderXs,
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.bellRing,
                    size: 14,
                    color: colors.onDangerTint,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Matched by another participant (${bid.amount.formattedWithCurrency}).',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onDangerTint,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (bid.isSettled) ...[
            const SizedBox(height: NatiSpacing.sm),
            WinningNumberStrip(bid: bid),
          ],
          const SizedBox(height: NatiSpacing.sm),
          Divider(color: colors.border),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR BID',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textTertiary,
                        fontSize: 10,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      bid.amount.formattedWithCurrency,
                      style: NatiTypography.tabular(
                        textTheme.titleLarge!.copyWith(
                          fontSize: 20.5,
                          color: isWinner
                              ? colors.successText
                              : colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onOpenReceipt,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 40),
                  foregroundColor: colors.accentText,
                ),
                icon: const Icon(LucideIcons.receipt, size: 15),
                label: Text(
                  bid.ticketReference,
                  style: NatiTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: colors.accentText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (showDemoDuplicateTrigger) ...[
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onSimulateDuplicate,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: colors.textSecondary,
                ),
                icon: const Icon(LucideIcons.flaskConical, size: 14),
                label: Text(
                  'Simulate Competitor Duplicate',
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SheetDetailRow extends StatelessWidget {
  const _SheetDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: NatiSpacing.xs),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(label, style: textTheme.bodyMedium)),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: NatiTypography.tabular(textTheme.labelLarge!),
            ),
          ),
        ],
      ),
    );
  }
}
