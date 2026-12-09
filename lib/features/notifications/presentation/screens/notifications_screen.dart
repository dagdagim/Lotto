import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../domain/models/app_notification.dart';
import '../providers/notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(AppNotificationType type) => switch (type) {
    AppNotificationType.paymentSuccess => LucideIcons.circleCheck,
    AppNotificationType.bidAccepted => LucideIcons.ticket,
    AppNotificationType.bidStatusChanged => LucideIcons.triangleAlert,
    AppNotificationType.auctionClosingSoon => LucideIcons.clock,
    AppNotificationType.resultsAvailable => LucideIcons.fileCheck,
    AppNotificationType.winnerAnnounced => LucideIcons.trophy,
    AppNotificationType.deliveryUpdate => LucideIcons.truck,
    AppNotificationType.newAuction => LucideIcons.gift,
  };

  NatiBadgeTone _toneFor(AppNotificationType type) => switch (type) {
    AppNotificationType.paymentSuccess => NatiBadgeTone.success,
    AppNotificationType.bidAccepted => NatiBadgeTone.dark,
    AppNotificationType.bidStatusChanged => NatiBadgeTone.danger,
    AppNotificationType.auctionClosingSoon => NatiBadgeTone.warning,
    AppNotificationType.resultsAvailable => NatiBadgeTone.cobalt,
    AppNotificationType.winnerAnnounced => NatiBadgeTone.warning,
    AppNotificationType.deliveryUpdate => NatiBadgeTone.neutral,
    AppNotificationType.newAuction => NatiBadgeTone.success,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final notificationsAsync = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadNotificationsCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllRead(),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.accentText,
              ),
              child: const Text('Mark All Read'),
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return notificationsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(NatiSpacing.md),
                child: NatiSkeletonBox(height: 120),
              ),
              error: (_, __) => Padding(
                padding: const EdgeInsets.all(NatiSpacing.md),
                child: NatiEmptyState.error(
                  message: 'Could not load notifications.',
                  onRetry: () =>
                      ref.read(notificationsProvider.notifier).refresh(),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(NatiSpacing.md),
                    child: NatiEmptyState(
                      icon: LucideIcons.bellOff,
                      title: 'No notifications yet',
                      message:
                          'Payment confirmations, bid uniqueness updates, closing reminders, and winner alerts will appear here.',
                      actionLabel: 'Browse Auctions',
                      onAction: () => context.go('/auctions'),
                    ),
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: NatiSpacing.md,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: NatiSpacing.sm),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: maxWidth > 720 ? 720 : maxWidth,
                        ),
                        child: NatiCard(
                          onTap: () async {
                            await ref
                                .read(notificationsProvider.notifier)
                                .markAsRead(item.id);
                            if (item.auctionId != null && context.mounted) {
                              context.push('/auctions/${item.auctionId}');
                            }
                          },
                          borderColor: item.isRead
                              ? colors.border
                              : colors.accent.withValues(alpha: 0.45),
                          backgroundColor: item.isRead
                              ? colors.surface
                              : colors.accentTint.withValues(alpha: 0.45),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: NatiStatusBadge(
                                        label: item.type.label,
                                        tone: _toneFor(item.type),
                                        icon: _iconFor(item.type),
                                        compact: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: NatiSpacing.xs),
                                  if (!item.isRead)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: colors.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  Text(
                                    EtbFormatter.formatShortDate(
                                      item.createdAt,
                                    ),
                                    style: textTheme.labelSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              Text(item.title, style: textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(item.body, style: textTheme.bodyMedium),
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
