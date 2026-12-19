import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_motion_widgets.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../domain/models/bid_entry.dart';
import '../../domain/models/payment_intent.dart';

class BidSuccessScreen extends StatelessWidget {
  const BidSuccessScreen({super.key, required this.result});

  final BidBatchSubmissionResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final bids = result.bids;
    final entry = bids.first;
    final isUnique = entry.status == BidStatus.currentlyUnique;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Bid Confirmed'),
      ),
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
                    maxWidth: maxWidth > 560 ? 560 : maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Interactive 3D Verified Ticket Stub
                      NatiInteractiveTicket3D(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(NatiSpacing.lg),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [colors.inkDark, colors.inkDarkEnd],
                            ),
                            borderRadius: NatiRadii.borderXl,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: colors.inkDark.withValues(alpha: 0.24),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: isUnique
                                          ? colors.successTint
                                          : colors.dangerTint,
                                      borderRadius: NatiRadii.borderSm,
                                    ),
                                    child: Icon(
                                      isUnique
                                          ? LucideIcons.circleCheck
                                          : LucideIcons.copy,
                                      size: 24,
                                      color: isUnique
                                          ? colors.onSuccessTint
                                          : colors.onDangerTint,
                                    ),
                                  ),
                                  const Spacer(),
                                  NatiStatusBadge(
                                    label: entry.status.badgeLabel,
                                    tone: isUnique
                                        ? NatiBadgeTone.success
                                        : NatiBadgeTone.danger,
                                    icon: isUnique
                                        ? LucideIcons.circleCheck
                                        : LucideIcons.copy,
                                  ),
                                ],
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              Text(
                                bids.length == 1
                                    ? 'Ticket Issued & Bid Accepted'
                                    : '${bids.length} Tickets Issued & Bids Accepted',
                                style: textTheme.headlineMedium?.copyWith(
                                  color: colors.onInkDark,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                entry.auctionTitle,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: colors.onInkDark.withValues(
                                    alpha: 0.78,
                                  ),
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              Divider(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  spacing: NatiSpacing.sm,
                                  runSpacing: NatiSpacing.xs,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.end,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'ACCEPTED BID',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.onInkDark.withValues(
                                              alpha: 0.65,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          entry.amount.formattedWithCurrency,
                                          style: NatiTypography.tabular(
                                            textTheme.displayLarge!.copyWith(
                                              color: colors.onInkDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      entry.ticketReference,
                                      style: NatiTypography.tabular(
                                        textTheme.labelLarge!.copyWith(
                                          // Brass reads at >= 4.5:1 on ink.
                                          color: colors.amber,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      if (bids.length > 1) ...[
                        NatiCard(
                          child: Padding(
                            padding: const EdgeInsets.all(NatiSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your tickets',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: NatiSpacing.sm),
                                for (final bid in bids) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${bid.amount.formattedWithCurrency} · ${bid.ticketReference}',
                                          style: NatiTypography.tabular(
                                            textTheme.labelLarge!,
                                          ),
                                        ),
                                      ),
                                      NatiStatusBadge(
                                        label: bid.status.badgeLabel,
                                        tone:
                                            bid.status ==
                                                BidStatus.currentlyUnique
                                            ? NatiBadgeTone.success
                                            : NatiBadgeTone.danger,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  if (bid != bids.last)
                                    const SizedBox(height: NatiSpacing.xs),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: NatiSpacing.md),
                      ],
                      NatiCard(
                        elevated: false,
                        backgroundColor: isUnique
                            ? colors.successTint
                            : colors.dangerTint,
                        borderColor: (isUnique ? colors.success : colors.danger)
                            .withValues(alpha: 0.3),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(
                              isUnique
                                  ? LucideIcons.sparkles
                                  : LucideIcons.triangleAlert,
                              size: 18,
                              color: isUnique
                                  ? colors.onSuccessTint
                                  : colors.onDangerTint,
                            ),
                            const SizedBox(width: NatiSpacing.sm),
                            Expanded(
                              child: Text(
                                isUnique
                                    ? 'Unique now—status updates if matched before closure.'
                                    : 'Already matched—submit a different amount while open.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: isUnique
                                      ? colors.onSuccessTint
                                      : colors.onDangerTint,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ReceiptRow(
                              label: 'Receipt',
                              value: result.receiptId,
                            ),
                            _ReceiptRow(
                              label: 'Provider',
                              value: result.paymentReference,
                            ),
                            _ReceiptRow(
                              label: 'Tickets',
                              value: bids.length.toString(),
                            ),
                            _ReceiptRow(
                              label: 'Paid',
                              value: result.totalPaidEtb == 0
                                  ? 'FREE (every 10th ticket)'
                                  : '${result.totalPaidEtb}.00 ETB (${entry.paymentMethodLabel})'
                                        '${result.bids.any((b) => b.isFree) ? ' · includes a free ticket' : ''}',
                            ),
                            _ReceiptRow(
                              label: 'Time',
                              value: EtbFormatter.formatDateTime(
                                result.verifiedAt,
                              ),
                              isLast: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      NatiButton(
                        label: 'View in My Bids',
                        icon: LucideIcons.ticket,
                        onPressed: () => context.go('/my-bids'),
                      ),
                      const SizedBox(height: NatiSpacing.xs),
                      NatiButton(
                        label: 'Bid Again on This Lot',
                        variant: NatiButtonVariant.outline,
                        icon: LucideIcons.plus,
                        onPressed: () => context.pushReplacement(
                          '/auctions/${entry.auctionId}/bid',
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.xs),
                      NatiButton(
                        label: 'Back to Home',
                        variant: NatiButtonVariant.ghost,
                        onPressed: () => context.go('/home'),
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

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
