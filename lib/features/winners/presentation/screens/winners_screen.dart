import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_product_image.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../providers/winners_providers.dart';

class WinnersScreen extends ConsumerWidget {
  const WinnersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final winnersAsync = ref.watch(winnersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Official Winners')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: NatiSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth > 760 ? 760 : maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NatiCard(
                        backgroundColor: colors.inkDark,
                        borderColor: colors.inkDark,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.shieldCheck,
                              size: 22,
                              color: colors.success,
                            ),
                            const SizedBox(width: NatiSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Verified Results',
                                    style: textTheme.titleMedium?.copyWith(
                                      color: colors.onInkDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Winner initials & city publish only with consent.',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.onInkDark.withValues(
                                        alpha: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      winnersAsync.when(
                        loading: () => const NatiAuctionCardSkeleton(),
                        error: (_, __) => NatiEmptyState.error(
                          message: 'Unable to load verified winners.',
                          onRetry: () => ref.invalidate(winnersProvider),
                        ),
                        data: (winners) {
                          if (winners.isEmpty) {
                            return const NatiEmptyState(
                              icon: LucideIcons.trophy,
                              title: 'No closed auctions yet',
                              message:
                                  'Verified auction outcomes will appear here once active lots finalize.',
                            );
                          }

                          return Column(
                            children: winners.map((winner) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: NatiSpacing.md,
                                ),
                                child: NatiCard(
                                  padding: EdgeInsets.zero,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      NatiProductImage(
                                        assetOrUrl: winner.productImage,
                                        semanticLabel: winner.productTitle,
                                        aspectRatio: 16 / 9,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(
                                                NatiRadii.md,
                                              ),
                                            ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(
                                          NatiSpacing.md,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: NatiSpacing.xs,
                                              runSpacing: NatiSpacing.xs,
                                              children: [
                                                NatiStatusBadge(
                                                  label: winner
                                                      .officialStatusLabel,
                                                  tone: NatiBadgeTone.success,
                                                  icon: LucideIcons.circleCheck,
                                                  compact: true,
                                                ),
                                                NatiStatusBadge(
                                                  label: winner.lotCode,
                                                  tone: NatiBadgeTone.neutral,
                                                  icon: LucideIcons.hash,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(
                                              height: NatiSpacing.sm,
                                            ),
                                            Text(
                                              winner.productTitle,
                                              style: textTheme.titleLarge,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              winner.publicWinnerLine,
                                              style: textTheme.bodyLarge,
                                            ),
                                            const SizedBox(
                                              height: NatiSpacing.md,
                                            ),
                                            Container(
                                              padding: const EdgeInsets.all(
                                                NatiSpacing.sm,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.surfaceMuted,
                                                borderRadius:
                                                    NatiRadii.borderSm,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          'WINNING LOWEST UNIQUE BID',
                                                          style: textTheme
                                                              .labelSmall,
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          winner
                                                              .winningBid
                                                              .formattedWithCurrency,
                                                          style: NatiTypography.tabular(
                                                            textTheme
                                                                .titleLarge!
                                                                .copyWith(
                                                                  color: colors
                                                                      .successText,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.end,
                                                    children: [
                                                      Text(
                                                        'CLOSED DATE',
                                                        style: textTheme
                                                            .labelSmall,
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        EtbFormatter.formatShortDate(
                                                          winner.closedAt,
                                                        ),
                                                        style: textTheme
                                                            .labelLarge,
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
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
