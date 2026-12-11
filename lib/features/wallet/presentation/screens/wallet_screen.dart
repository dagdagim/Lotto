import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../domain/models/wallet.dart';
import '../providers/wallet_providers.dart';

/// Balance, "Add money", and the member's deposits and wallet activity.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(walletProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Nati Wallet')),
      body: SafeArea(
        child: walletAsync.when(
          skipLoadingOnReload: true,
          loading: () => const Padding(
            padding: EdgeInsets.all(NatiSpacing.md),
            child: NatiSkeletonBox(height: 160),
          ),
          error: (_, __) => Padding(
            padding: const EdgeInsets.all(NatiSpacing.md),
            child: NatiEmptyState.error(
              message: 'Unable to load your wallet.',
              onRetry: () => ref.invalidate(walletProvider),
            ),
          ),
          data: (wallet) => RefreshIndicator(
            onRefresh: () => ref.read(walletProvider.notifier).refresh(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final pad = NatiSpacing.pageHorizontalPadding(
                  constraints.maxWidth,
                );
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: pad,
                    vertical: NatiSpacing.md,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            WalletBalanceCard(
                              wallet: wallet,
                              onAddMoney: () => context.push('/wallet/deposit'),
                            ),
                            const SizedBox(height: NatiSpacing.lg),
                            Text('Deposits', style: textTheme.titleMedium),
                            const SizedBox(height: NatiSpacing.xs),
                            if (wallet.deposits.isEmpty)
                              Text(
                                'No deposits yet. Tap Add Money to top up by Telebirr or CBE.',
                                style: textTheme.bodyMedium,
                              )
                            else
                              for (final d in wallet.deposits) ...[
                                _DepositTile(deposit: d),
                                const SizedBox(height: NatiSpacing.xs),
                              ],
                            if (wallet.transactions.isNotEmpty) ...[
                              const SizedBox(height: NatiSpacing.lg),
                              Text(
                                'Wallet activity',
                                style: textTheme.titleMedium,
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              NatiCard(
                                elevated: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NatiSpacing.sm,
                                  vertical: NatiSpacing.xxs,
                                ),
                                child: Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < wallet.transactions.length;
                                      i++
                                    ) ...[
                                      if (i > 0) const Divider(height: 1),
                                      _TransactionRow(
                                        entry: wallet.transactions[i],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark balance card; also used at the top of the deposit history.
class WalletBalanceCard extends StatelessWidget {
  const WalletBalanceCard({
    super.key,
    required this.wallet,
    required this.onAddMoney,
  });

  final WalletSummary wallet;
  final VoidCallback onAddMoney;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final pending = wallet.pendingEtb;

    return Container(
      padding: const EdgeInsets.all(NatiSpacing.md),
      decoration: BoxDecoration(
        color: colors.inkDark,
        borderRadius: NatiRadii.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.wallet, size: 18, color: colors.onInkDark),
              const SizedBox(width: NatiSpacing.xs),
              Text(
                'Balance',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.onInkDark.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
          const SizedBox(height: NatiSpacing.xs),
          Semantics(
            label: 'Wallet balance ${formatEtb(wallet.balanceEtb)} birr',
            excludeSemantics: true,
            child: Text(
              '${formatEtb(wallet.balanceEtb)} ETB',
              style: NatiTypography.tabular(
                textTheme.displayLarge!.copyWith(
                  fontSize: 34,
                  color: colors.onInkDark,
                ),
              ),
            ),
          ),
          if (pending > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${formatEtb(pending)} ETB waiting for approval',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onInkDark.withValues(alpha: 0.75),
              ),
            ),
          ],
          const SizedBox(height: NatiSpacing.md),
          NatiButton(
            label: 'Add Money',
            icon: LucideIcons.plus,
            variant: NatiButtonVariant.inverse,
            onPressed: onAddMoney,
          ),
        ],
      ),
    );
  }
}

class _DepositTile extends StatelessWidget {
  const _DepositTile({required this.deposit});

  final WalletDeposit deposit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.natiColors;
    final (tone, icon) = switch (deposit.status) {
      DepositStatus.pending => (NatiBadgeTone.warning, LucideIcons.clock),
      DepositStatus.approved => (NatiBadgeTone.success, LucideIcons.circleCheck),
      DepositStatus.rejected => (NatiBadgeTone.danger, LucideIcons.circleX),
    };
    final credited = deposit.approvedAmountEtb;

    return NatiCard(
      elevated: false,
      padding: const EdgeInsets.all(NatiSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${deposit.channel.title} deposit',
                  style: textTheme.titleSmall,
                ),
              ),
              Text(
                '${formatEtb(credited ?? deposit.amountEtb)} ETB',
                style: NatiTypography.tabular(textTheme.titleMedium!),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: NatiSpacing.xs,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              NatiStatusBadge(
                label: deposit.status.label,
                tone: tone,
                icon: icon,
                compact: true,
              ),
              Text(
                EtbFormatter.formatDateTime(deposit.createdAt),
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          if (deposit.transactionId != null) ...[
            const SizedBox(height: 4),
            Text(
              'Transaction ID ${deposit.transactionId}',
              style: NatiTypography.tabular(textTheme.labelSmall!),
            ),
          ],
          if (credited != null && credited != deposit.amountEtb) ...[
            const SizedBox(height: 4),
            Text(
              'You entered ${formatEtb(deposit.amountEtb)} ETB; ${formatEtb(credited)} ETB arrived.',
              style: textTheme.bodySmall,
            ),
          ],
          if (deposit.rejectionReason != null) ...[
            const SizedBox(height: 4),
            Text(
              deposit.rejectionReason!,
              style: textTheme.bodySmall?.copyWith(color: colors.dangerText),
            ),
          ],
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.entry});

  final WalletTransaction entry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.natiColors;
    final incoming = entry.amountEtb >= 0;
    final title = switch (entry.kind) {
      WalletEntryKind.deposit => 'Deposit',
      WalletEntryKind.ticketPurchase => 'Tickets',
      WalletEntryKind.refund => 'Refund',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(
            incoming ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
            size: 18,
            color: incoming ? colors.successText : colors.textSecondary,
          ),
          const SizedBox(width: NatiSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.labelLarge),
                Text(
                  entry.note.isEmpty
                      ? EtbFormatter.formatDateTime(entry.createdAt)
                      : '${entry.note} · ${EtbFormatter.formatDateTime(entry.createdAt)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${incoming ? '+' : '−'}${formatEtb(entry.amountEtb.abs())}',
            style: NatiTypography.tabular(
              textTheme.titleSmall!.copyWith(
                color: incoming ? colors.successText : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
