import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/auction_rules.dart';
import '../../../../core/constants/free_ticket_rule.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/utils/bid_amount.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_skeleton.dart';
import '../../../auctions/domain/models/auction.dart';
import '../../../auctions/presentation/providers/auction_providers.dart';
import '../../../wallet/domain/models/wallet.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../data/bidding_repository.dart';
import '../../domain/models/payment_intent.dart';
import '../providers/bidding_providers.dart';
import '../widgets/free_ticket_progress.dart';

class BidCheckoutScreen extends ConsumerStatefulWidget {
  const BidCheckoutScreen({
    super.key,
    required this.auctionId,
    this.resumeIntentId,
  });

  final String auctionId;

  /// A Chapa payment started before the app was closed; picked up on open.
  final String? resumeIntentId;

  @override
  ConsumerState<BidCheckoutScreen> createState() => _BidCheckoutScreenState();
}

class _BidCheckoutScreenState extends ConsumerState<BidCheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final List<TextEditingController> _bidControllers = [TextEditingController()];
  SimulatedPaymentOutcome _demoOutcome = SimulatedPaymentOutcome.normalSuccess;

  @override
  void initState() {
    super.initState();
    final intentId = widget.resumeIntentId;
    if (intentId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final result = await ref
            .read(checkoutControllerProvider.notifier)
            .resumePayment(intentId);
        if (result != null && mounted) {
          context.pushReplacement(
            '/auctions/${widget.auctionId}/success',
            extra: result,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _bidControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submitPayment(Auction auction) async {
    if (!_formKey.currentState!.validate()) return;
    final amounts = <BidAmount>[];
    for (final controller in _bidControllers) {
      final amount = BidAmount.tryParse(controller.text);
      if (amount == null) return;
      amounts.add(amount);
    }

    final result = await ref
        .read(checkoutControllerProvider.notifier)
        .payAndSubmitBids(
          auction: auction,
          amounts: amounts,
          demoOutcome: _demoOutcome,
        );

    if (result != null && mounted) {
      context.pushReplacement('/auctions/${auction.id}/success', extra: result);
    }
  }

  /// Opens "Add money" with what's missing (at least the smallest deposit).
  Future<void> _addMoney(int missingEtb) async {
    final minimum =
        ref.read(walletProvider).valueOrNull?.minDepositEtb.ceil() ?? 10;
    final amount = missingEtb < minimum ? minimum : missingEtb;
    await context.push('/wallet/deposit?amount=$amount');
    if (!mounted) return;
    await ref.read(walletProvider.notifier).refresh();
    ref.read(checkoutControllerProvider.notifier).resetFlow();
  }

  Set<BidAmount> _occupiedAmounts(int index, Set<BidAmount> alreadyPicked) {
    final occupied = {...alreadyPicked};
    for (var i = 0; i < _bidControllers.length; i++) {
      if (i == index) continue;
      final amount = BidAmount.tryParse(_bidControllers[i].text);
      if (amount != null) occupied.add(amount);
    }
    return occupied;
  }

  void _addTicket() {
    if (_bidControllers.length >= 10) return;
    ref.read(checkoutControllerProvider.notifier).resetFlow();
    setState(() => _bidControllers.add(TextEditingController()));
  }

  void _removeTicket(int index) {
    final controller = _bidControllers.removeAt(index);
    controller.dispose();
    ref.read(checkoutControllerProvider.notifier).resetFlow();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final config = ref.watch(appConfigProvider);
    final auctionAsync = ref.watch(auctionByIdProvider(widget.auctionId));
    final checkoutState = ref.watch(checkoutControllerProvider);
    // Tickets this member already holds on this lot: each number can be used
    // once, and every 10th ticket is free.
    final heldHere =
        ref
            .watch(myBidsProvider)
            .valueOrNull
            ?.where((b) => b.auctionId == widget.auctionId)
            .toList() ??
        const [];
    final picked = heldHere.map((b) => b.amount).toSet();
    final ownedHere = heldHere.length;
    final freeInOrder = freeTicketsInOrder(ownedHere, _bidControllers.length);
    final wallet = ref.watch(walletProvider);
    final ticketPrice =
        ref
            .watch(auctionByIdProvider(widget.auctionId))
            .valueOrNull
            ?.ticketPriceEtb ??
        0;
    final dueEtb = ticketPrice * (_bidControllers.length - freeInOrder);
    final balance = wallet.valueOrNull?.balanceEtb;
    final payingByWallet =
        checkoutState.selectedMethod == PaymentProviderMethod.wallet;
    // Whole birr still missing for this order (0 when the wallet covers it).
    final missingEtb = payingByWallet && balance != null && balance < dueEtb
        ? (dueEtb - balance).ceil()
        : 0;

    return PopScope(
      canPop: !checkoutState.isProcessing,
      child: Scaffold(
        // The catalogue refreshes every 15 s; keep the form (and a payment in
        // progress) on screen instead of flashing the loading skeleton.
        body: auctionAsync.when(
          skipLoadingOnReload: true,
          loading: () => const SafeArea(
            child: Padding(
              padding: EdgeInsets.all(NatiSpacing.md),
              child: NatiAuctionCardSkeleton(),
            ),
          ),
          error: (_, __) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(NatiSpacing.md),
              child: NatiEmptyState.error(
                message: 'Could not load checkout.',
                onRetry: () =>
                    ref.invalidate(auctionByIdProvider(widget.auctionId)),
              ),
            ),
          ),
          data: (auction) {
            if (auction == null || !auction.isAcceptingBids) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(NatiSpacing.md),
                  child: NatiEmptyState(
                    icon: LucideIcons.lock,
                    title: 'Auction Unavailable',
                    message: 'This auction is not accepting bids.',
                    actionLabel: 'Browse Auctions',
                    onAction: () => context.go('/auctions'),
                  ),
                ),
              );
            }

            return SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPad = NatiSpacing.pageHorizontalPadding(
                    constraints.maxWidth,
                  );
                  final maxWidth = NatiSpacing.maxContentWidth(
                    constraints.maxWidth,
                  );

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: NatiSpacing.md,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: maxWidth > 620 ? 620 : maxWidth,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Place Your Bid',
                                          style: textTheme.displayLarge
                                              ?.copyWith(fontSize: 28),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${auction.title} • ${auction.ticketPriceEtb} ETB Entry',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: NatiSpacing.xs),
                                  Semantics(
                                    button: true,
                                    label: 'Close checkout',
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
                                          onTap: checkoutState.isProcessing
                                              ? null
                                              : () =>
                                                    Navigator.of(context).pop(),
                                          customBorder: const CircleBorder(),
                                          child: Padding(
                                            padding: const EdgeInsets.all(13),
                                            child: Icon(
                                              LucideIcons.x,
                                              size: 20,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NatiSpacing.sm,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.accentTint,
                                  borderRadius: NatiRadii.borderMd,
                                  border: Border.all(
                                    color: colors.accent.withValues(
                                      alpha: 0.25,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.shield,
                                      size: 16,
                                      color: colors.onAccentTint,
                                    ),
                                    const SizedBox(width: NatiSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        'Up to 10 tickets · unique bids · one combined payment.',
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: colors.onAccentTint,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.sm),
                              FreeTicketProgress(owned: ownedHere),
                              const SizedBox(height: NatiSpacing.md),
                              for (
                                var index = 0;
                                index < _bidControllers.length;
                                index++
                              ) ...[
                                _BidInputCard(
                                  label: 'Ticket ${index + 1}',
                                  controller: _bidControllers[index],
                                  picked: _occupiedAmounts(index, picked),
                                  enabled: !checkoutState.isProcessing,
                                  canRemove: _bidControllers.length > 1,
                                  onRemove: () => _removeTicket(index),
                                  onChanged: (_) {
                                    ref
                                        .read(
                                          checkoutControllerProvider.notifier,
                                        )
                                        .resetFlow();
                                    setState(() {});
                                  },
                                ),
                                if (index < _bidControllers.length - 1)
                                  const SizedBox(height: NatiSpacing.xs),
                              ],
                              if (picked.isNotEmpty) ...[
                                const SizedBox(height: NatiSpacing.xs),
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.ticketCheck,
                                      size: 14,
                                      color: colors.textTertiary,
                                    ),
                                    const SizedBox(width: NatiSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        'Already used: ${(picked.toList()..sort()).map((amount) => amount.formatted).join(' · ')}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed:
                                      checkoutState.isProcessing ||
                                          _bidControllers.length >= 10
                                      ? null
                                      : _addTicket,
                                  icon: const Icon(LucideIcons.plus, size: 18),
                                  label: Text(
                                    _bidControllers.length >= 10
                                        ? 'Maximum 10 tickets'
                                        : 'Add another ticket (${_bidControllers.length}/10)',
                                  ),
                                ),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              Text(
                                'Payment Method',
                                style: textTheme.titleMedium,
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              _WalletMethodCard(
                                wallet: wallet.valueOrNull,
                                selected:
                                    checkoutState.selectedMethod ==
                                    PaymentProviderMethod.wallet,
                                enabled: !checkoutState.isProcessing,
                                dueEtb: dueEtb,
                                onTap: () => ref
                                    .read(checkoutControllerProvider.notifier)
                                    .selectMethod(PaymentProviderMethod.wallet),
                                onAddMoney: () => _addMoney(missingEtb),
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              GridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                mainAxisSpacing: NatiSpacing.xs,
                                crossAxisSpacing: NatiSpacing.xs,
                                childAspectRatio: 2.7,
                                children: PaymentProviderMethod.values
                                    .where(
                                      (m) => m != PaymentProviderMethod.wallet,
                                    )
                                    .map((method) {
                                      final selected =
                                          checkoutState.selectedMethod ==
                                          method;
                                      final comingSoon =
                                          method.comingSoon &&
                                          !config.useDemoData;
                                      return _CompactMethodCard(
                                        method: method,
                                        selected: selected && !comingSoon,
                                        comingSoon: comingSoon,
                                        enabled:
                                            !checkoutState.isProcessing &&
                                            !comingSoon,
                                        onTap: () => ref
                                            .read(
                                              checkoutControllerProvider
                                                  .notifier,
                                            )
                                            .selectMethod(method),
                                      );
                                    })
                                    .toList(),
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              _PaymentSummaryCard(
                                auction: auction,
                                bidTexts: _bidControllers
                                    .map((controller) => controller.text)
                                    .toList(),
                                freeTickets: freeInOrder,
                                method: checkoutState.selectedMethod,
                              ),
                              if (checkoutState.isProcessing) ...[
                                const SizedBox(height: NatiSpacing.md),
                                _VerificationProgressCard(
                                  phase: checkoutState.phase,
                                ),
                              ],
                              if (checkoutState.failure != null) ...[
                                const SizedBox(height: NatiSpacing.md),
                                _PaymentErrorCard(
                                  failure: checkoutState.failure!,
                                  onRetry: () {
                                    setState(
                                      () => _demoOutcome =
                                          SimulatedPaymentOutcome.normalSuccess,
                                    );
                                    _submitPayment(auction);
                                  },
                                ),
                              ],
                              const SizedBox(height: NatiSpacing.md),
                              if (missingEtb > 0)
                                NatiButton(
                                  label:
                                      'Add $missingEtb ${AuctionRules.currencyCode} to Wallet',
                                  variant: NatiButtonVariant.primary,
                                  icon: LucideIcons.wallet,
                                  onPressed: checkoutState.isProcessing
                                      ? null
                                      : () => _addMoney(missingEtb),
                                )
                              else
                                NatiButton(
                                  label: freeInOrder == _bidControllers.length
                                      ? 'Get Free Ticket'
                                      : 'Pay ${auction.ticketPriceEtb * (_bidControllers.length - freeInOrder)} ${AuctionRules.currencyCode}',
                                  variant: NatiButtonVariant.primary,
                                  icon: freeInOrder == _bidControllers.length
                                      ? LucideIcons.gift
                                      : LucideIcons.lock,
                                  isLoading: checkoutState.isProcessing,
                                  onPressed: () => _submitPayment(auction),
                                ),
                              if (config.useDemoData) ...[
                                const SizedBox(height: NatiSpacing.sm),
                                _CompactDemoToggle(
                                  value: _demoOutcome,
                                  enabled: !checkoutState.isProcessing,
                                  onChanged: (next) =>
                                      setState(() => _demoOutcome = next),
                                ),
                              ],
                              const SizedBox(height: NatiSpacing.lg),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Nati Wallet: the way to pay until the payment providers go live.
class _WalletMethodCard extends StatelessWidget {
  const _WalletMethodCard({
    required this.wallet,
    required this.selected,
    required this.enabled,
    required this.dueEtb,
    required this.onTap,
    required this.onAddMoney,
  });

  final WalletSummary? wallet;
  final bool selected;
  final bool enabled;
  final int dueEtb;
  final VoidCallback onTap;
  final VoidCallback onAddMoney;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final balance = wallet?.balanceEtb;
    final short = balance != null && balance < dueEtb;
    final pending = wallet?.pendingEtb ?? 0;
    final fg = selected ? colors.onAccentTint : colors.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      label: balance == null
          ? 'Nati Wallet'
          : 'Nati Wallet, balance ${formatEtb(balance)} birr',
      child: NatiCard(
        onTap: enabled ? onTap : null,
        elevated: false,
        backgroundColor: selected ? colors.accentTint : colors.surface,
        borderColor: selected ? colors.accent : colors.border,
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Icon(
              LucideIcons.wallet,
              size: 20,
              color: selected ? colors.onAccentTint : colors.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Nati Wallet',
                    style: textTheme.labelLarge?.copyWith(color: fg),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    balance == null
                        ? 'Loading balance…'
                        : 'Balance ${formatEtb(balance)} ETB'
                              '${pending > 0 ? ' · ${formatEtb(pending)} ETB pending' : ''}',
                    style: NatiTypography.tabular(
                      textTheme.bodySmall!.copyWith(
                        color: short && selected
                            ? colors.dangerText
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: enabled ? onAddMoney : null,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add money'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactMethodCard extends StatelessWidget {
  const _CompactMethodCard({
    required this.method,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.comingSoon = false,
  });

  final PaymentProviderMethod method;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final bool comingSoon;

  IconData _iconFor(PaymentProviderMethod m) => switch (m) {
    PaymentProviderMethod.wallet => LucideIcons.wallet,
    PaymentProviderMethod.telebirr => LucideIcons.smartphone,
    PaymentProviderMethod.cbeBirr => LucideIcons.landmark,
    PaymentProviderMethod.chapa => LucideIcons.zap,
    PaymentProviderMethod.bankCard => LucideIcons.creditCard,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      enabled: !comingSoon,
      label: comingSoon ? '${method.title}, coming soon' : method.title,
      child: Opacity(
        opacity: comingSoon ? 0.55 : 1,
        child: NatiCard(
          onTap: enabled ? onTap : null,
          elevated: false,
          backgroundColor: selected ? colors.accentTint : colors.surface,
          borderColor: selected ? colors.accent : colors.border,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(
                _iconFor(method),
                size: 18,
                color: selected ? colors.onAccentTint : colors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        color: selected
                            ? colors.onAccentTint
                            : colors.textPrimary,
                      ),
                    ),
                    if (comingSoon)
                      Text(
                        'Coming soon',
                        maxLines: 1,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BidInputCard extends StatelessWidget {
  const _BidInputCard({
    required this.label,
    required this.controller,
    required this.picked,
    required this.enabled,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final Set<BidAmount> picked;
  final bool enabled;
  final bool canRemove;
  final VoidCallback onRemove;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return NatiCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Text(label, style: textTheme.labelLarge?.copyWith(fontSize: 13)),
          const SizedBox(width: NatiSpacing.xs),
          Expanded(
            child: TextFormField(
              controller: controller,
              enabled: enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                LengthLimitingTextInputFormatter(5),
              ],
              validator: (value) {
                final invalid = Validators.validateBidAmount(value);
                if (invalid != null) return invalid;
                final amount = BidAmount.tryParse(value ?? '');
                if (amount != null && picked.contains(amount)) {
                  return 'Already used. Choose another bid.';
                }
                return null;
              },
              onChanged: onChanged,
              style: NatiTypography.tabular(
                textTheme.titleLarge!.copyWith(
                  fontSize: 20,
                  color: colors.textPrimary,
                ),
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: '1.35',
                suffixText: AuctionRules.currencyCode,
                suffixStyle: textTheme.labelSmall?.copyWith(
                  color: colors.accentText,
                  fontWeight: FontWeight.w700,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                errorMaxLines: 2,
              ),
            ),
          ),
          if (canRemove) ...[
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Remove $label',
              onPressed: enabled ? onRemove : null,
              icon: const Icon(LucideIcons.x, size: 18),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(
                minWidth: NatiSpacing.minTouchTargetAndroid,
                minHeight: NatiSpacing.minTouchTargetAndroid,
              ),
              padding: EdgeInsets.zero,
              color: colors.textSecondary,
            ),
          ],
        ],
      ),
    );
  }
}

class _CompactDemoToggle extends StatelessWidget {
  const _CompactDemoToggle({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final SimulatedPaymentOutcome value;
  final bool enabled;
  final ValueChanged<SimulatedPaymentOutcome> onChanged;

  String _labelFor(SimulatedPaymentOutcome o) => switch (o) {
    SimulatedPaymentOutcome.normalSuccess => 'Success',
    SimulatedPaymentOutcome.providerDeclined => 'Declined',
    SimulatedPaymentOutcome.reconciliationNeeded => 'Reconcile',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return NatiCard(
      elevated: false,
      backgroundColor: colors.surfaceMuted,
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        dense: true,
        shape: const Border(),
        trailing: Icon(
          LucideIcons.chevronDown,
          size: 16,
          color: colors.textSecondary,
        ),
        leading: Icon(
          LucideIcons.flaskConical,
          size: 16,
          color: colors.textSecondary,
        ),
        title: Text(
          'Demo simulation: ${_labelFor(value)}',
          style: textTheme.labelSmall?.copyWith(color: colors.textSecondary),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Wrap(
            spacing: NatiSpacing.xs,
            runSpacing: NatiSpacing.xs,
            children: SimulatedPaymentOutcome.values.map((o) {
              final selected = value == o;
              return ChoiceChip(
                label: Text(_labelFor(o)),
                selected: selected,
                onSelected: enabled ? (_) => onChanged(o) : null,
                selectedColor: colors.accentTint,
                labelStyle: textTheme.labelSmall?.copyWith(
                  color: selected ? colors.onAccentTint : colors.textPrimary,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _VerificationProgressCard extends StatelessWidget {
  const _VerificationProgressCard({required this.phase});

  final PaymentVerificationPhase phase;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    final label = switch (phase) {
      PaymentVerificationPhase.creatingIntent => 'Preparing ticket intent...',
      PaymentVerificationPhase.awaitingProviderConfirmation =>
        'Finish paying on the payment page, then come back here...',
      PaymentVerificationPhase.verifyingServer => 'Verifying payment & bid...',
      PaymentVerificationPhase.reconciling => 'Reconciling payment...',
      PaymentVerificationPhase.accepted => 'Bid accepted.',
      PaymentVerificationPhase.idle => 'Processing...',
      PaymentVerificationPhase.failed => 'Verification failed.',
    };

    return Semantics(
      liveRegion: true,
      child: NatiCard(
        elevated: false,
        backgroundColor: colors.accentTint,
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: colors.accentText,
              ),
            ),
            const SizedBox(width: NatiSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: textTheme.labelLarge?.copyWith(
                  color: colors.onAccentTint,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentErrorCard extends StatelessWidget {
  const _PaymentErrorCard({required this.failure, required this.onRetry});

  final AppFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    final isReconcile =
        failure is PaymentFailure &&
        (failure as PaymentFailure).needsReconciliation;

    return Semantics(
      liveRegion: true,
      child: NatiCard(
        elevated: false,
        backgroundColor: isReconcile ? colors.amberTint : colors.dangerTint,
        borderColor: isReconcile ? colors.amber : colors.danger,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isReconcile
                      ? LucideIcons.refreshCw
                      : LucideIcons.triangleAlert,
                  size: 18,
                  color: isReconcile ? colors.onAmberTint : colors.dangerText,
                ),
                const SizedBox(width: NatiSpacing.xs),
                Expanded(
                  child: Text(
                    isReconcile
                        ? 'Reconciliation Required'
                        : 'Payment Not Completed',
                    style: textTheme.titleMedium?.copyWith(
                      color: isReconcile
                          ? colors.onAmberTint
                          : colors.onDangerTint,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NatiSpacing.xs),
            Text(
              failure.message,
              style: textTheme.bodyMedium?.copyWith(
                color: isReconcile ? colors.onAmberTint : colors.onDangerTint,
              ),
            ),
            const SizedBox(height: NatiSpacing.sm),
            NatiButton(
              label: isReconcile ? 'Retry Verification' : 'Retry Payment',
              icon: LucideIcons.refreshCw,
              variant: NatiButtonVariant.outline,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({
    required this.auction,
    required this.bidTexts,
    required this.freeTickets,
    required this.method,
  });

  final Auction auction;
  final List<String> bidTexts;
  final int freeTickets;
  final PaymentProviderMethod method;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return NatiCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOTAL DUE',
                  style: NatiTypography.eyebrow(color: colors.textSecondary),
                ),
                const SizedBox(height: 3),
                Text(
                  freeTickets == bidTexts.length
                      ? 'Your ${kFreeTicketEvery}th ticket · free · no payment'
                      : freeTickets > 0
                      ? '${bidTexts.length} tickets · $freeTickets free · ${method.title}'
                      : '${bidTexts.length} tickets · ${auction.ticketPriceEtb} ETB each · ${method.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: NatiSpacing.sm),
          Text(
            freeTickets == bidTexts.length
                ? 'FREE'
                : '${auction.ticketPriceEtb * (bidTexts.length - freeTickets)}.00 ${AuctionRules.currencyCode}',
            style: NatiTypography.tabular(
              textTheme.titleLarge!.copyWith(
                fontSize: 20,
                color: colors.accentText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
