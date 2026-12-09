import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../domain/models/payment_receipt.dart';
import '../providers/profile_providers.dart';

class PaymentHistoryScreen extends ConsumerWidget {
  const PaymentHistoryScreen({super.key});

  NatiBadgeTone _toneFor(ReceiptStatus status) => switch (status) {
    ReceiptStatus.verified => NatiBadgeTone.success,
    ReceiptStatus.pendingReconciliation => NatiBadgeTone.warning,
    ReceiptStatus.refunded => NatiBadgeTone.neutral,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final receiptsAsync = ref.watch(paymentHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Payment History')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return receiptsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(NatiSpacing.md),
                child: NatiSkeletonBox(height: 110),
              ),
              error: (_, __) => Padding(
                padding: const EdgeInsets.all(NatiSpacing.md),
                child: NatiEmptyState.error(
                  message: 'Unable to load payment receipts.',
                  onRetry: () =>
                      ref.read(paymentHistoryProvider.notifier).refresh(),
                ),
              ),
              data: (receipts) {
                if (receipts.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(NatiSpacing.md),
                    child: NatiEmptyState(
                      icon: LucideIcons.receipt,
                      title: 'No receipts yet',
                      message:
                          'Verified entry ticket payments will appear here.',
                    ),
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: NatiSpacing.md,
                  ),
                  itemCount: receipts.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: NatiSpacing.sm),
                  itemBuilder: (context, index) {
                    final r = receipts[index];
                    final ticketLabel = r.ticketReferences.length > 1
                        ? '${r.ticketReferences.length} tickets: ${r.ticketReferences.join(', ')}'
                        : 'Ticket ${r.ticketReference}';
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: maxWidth > 720 ? 720 : maxWidth,
                        ),
                        child: NatiCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      r.auctionTitle,
                                      style: textTheme.titleMedium,
                                    ),
                                  ),
                                  Text(
                                    '${r.amountPaidEtb}.00 ETB',
                                    style: NatiTypography.tabular(
                                      textTheme.titleMedium!,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: NatiSpacing.xs,
                                runSpacing: NatiSpacing.xs,
                                children: [
                                  NatiStatusBadge(
                                    label: r.status.label,
                                    tone: _toneFor(r.status),
                                    icon: LucideIcons.circleCheck,
                                    compact: true,
                                  ),
                                  NatiStatusBadge(
                                    label: r.paymentMethod,
                                    tone: NatiBadgeTone.neutral,
                                    icon: LucideIcons.creditCard,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: NatiSpacing.sm),
                              Text(
                                'Receipt ${r.receiptId} • $ticketLabel',
                                style: NatiTypography.tabular(
                                  textTheme.labelSmall!,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Provider Ref: ${r.providerReference} • ${EtbFormatter.formatDateTime(r.issuedAt)}',
                                style: textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
