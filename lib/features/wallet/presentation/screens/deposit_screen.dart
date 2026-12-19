import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_empty_state.dart';
import '../../../../core/widgets/nati_logo_loader.dart';
import '../../data/wallet_repository.dart';
import '../../domain/models/wallet.dart';
import '../providers/wallet_providers.dart';

/// Largest screenshot the server takes (it is shrunk before upload).
const _maxScreenshotBytes = 3 * 1024 * 1024;

/// Add money: send to Telebirr or CBE, then claim it with the transaction ID
/// and/or a screenshot. An admin approves it before the balance changes.
class DepositScreen extends ConsumerStatefulWidget {
  const DepositScreen({super.key, this.suggestedAmountEtb});

  /// Pre-filled amount, e.g. what's missing for a ticket order.
  final int? suggestedAmountEtb;

  @override
  ConsumerState<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends ConsumerState<DepositScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(
    text: widget.suggestedAmountEtb?.toString() ?? '',
  );
  final _transactionId = TextEditingController();
  DepositChannel _channel = DepositChannel.telebirr;
  DepositScreenshot? _screenshot;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _transactionId.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 75,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > _maxScreenshotBytes) {
        setState(
          () =>
              _error = 'That image is too large. Choose a smaller screenshot.',
        );
        return;
      }
      final name = file.name.isEmpty ? 'screenshot.jpg' : file.name;
      final lower = name.toLowerCase();
      final mime =
          file.mimeType ??
          (lower.endsWith('.png')
              ? 'image/png'
              : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg');
      setState(() {
        _error = null;
        _screenshot = DepositScreenshot(
          bytes: bytes,
          fileName: name,
          mimeType: mime,
        );
      });
    } catch (_) {
      setState(
        () => _error =
            "Couldn't open your photos. Add the transaction ID instead.",
      );
    }
  }

  Future<void> _submit(WalletSummary wallet) async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    if (_transactionId.text.trim().isEmpty && _screenshot == null) {
      setState(
        () =>
            _error = 'Add the transaction ID or a screenshot of the transfer.',
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref
          .read(walletRepositoryProvider)
          .submitDeposit(
            channel: _channel,
            amountEtb: double.parse(_amount.text.trim()),
            transactionId: _transactionId.text,
            screenshot: _screenshot,
          );
      await ref.read(walletProvider.notifier).refresh();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(LucideIcons.clock),
          title: const Text('Sent for approval'),
          content: const Text(
            'We will check your transfer and add the money to your wallet. '
            "You'll get a notification when it's approved.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) context.pop();
    } on AppFailure catch (e) {
      setState(
        () =>
            _error = [e.message, e.recoveryHint].whereType<String>().join(' '),
      );
    } catch (_) {
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletProvider);
    final textTheme = Theme.of(context).textTheme;
    final colors = context.natiColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Add Money')),
      body: SafeArea(
        child: walletAsync.when(
          skipLoadingOnReload: true,
          loading: () => const NatiPageLoader(),
          error: (_, __) => Padding(
            padding: const EdgeInsets.all(NatiSpacing.md),
            child: NatiEmptyState.error(
              message: 'Unable to load the deposit accounts.',
              onRetry: () => ref.invalidate(walletProvider),
            ),
          ),
          data: (wallet) {
            final account = wallet.accounts.firstWhere(
              (a) => a.channel == _channel,
              orElse: () => wallet.accounts.first,
            );
            return LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: NatiSpacing.pageHorizontalPadding(
                    constraints.maxWidth,
                  ),
                  vertical: NatiSpacing.md,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _StepTitle(number: 1, title: 'Send money to'),
                          const SizedBox(height: NatiSpacing.xs),
                          Row(
                            children: [
                              for (final a in wallet.accounts) ...[
                                if (a != wallet.accounts.first)
                                  const SizedBox(width: NatiSpacing.xs),
                                Expanded(
                                  child: _ChannelOption(
                                    account: a,
                                    selected: a.channel == _channel,
                                    enabled: !_submitting,
                                    onTap: () =>
                                        setState(() => _channel = a.channel),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          _AccountCard(account: account),
                          const SizedBox(height: NatiSpacing.lg),
                          _StepTitle(number: 2, title: 'Amount you sent'),
                          const SizedBox(height: NatiSpacing.xs),
                          TextFormField(
                            controller: _amount,
                            enabled: !_submitting,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d{0,6}(\.\d{0,2})?'),
                              ),
                            ],
                            style: NatiTypography.tabular(
                              textTheme.titleLarge!,
                            ),
                            decoration: const InputDecoration(
                              hintText: '0',
                              suffixText: 'ETB',
                            ),
                            validator: (value) {
                              final amount = double.tryParse(
                                value?.trim() ?? '',
                              );
                              if (amount == null) {
                                return 'Enter the amount you sent.';
                              }
                              if (amount < wallet.minDepositEtb) {
                                return 'The smallest deposit is ${formatEtb(wallet.minDepositEtb)} ETB.';
                              }
                              if (amount > wallet.maxDepositEtb) {
                                return 'The largest deposit is ${formatEtb(wallet.maxDepositEtb)} ETB.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          Wrap(
                            spacing: NatiSpacing.xs,
                            children: [
                              for (final quick in const [50, 100, 200, 500])
                                ActionChip(
                                  label: Text('$quick ETB'),
                                  onPressed: _submitting
                                      ? null
                                      : () => setState(
                                          () => _amount.text = '$quick',
                                        ),
                                ),
                            ],
                          ),
                          const SizedBox(height: NatiSpacing.lg),
                          _StepTitle(number: 3, title: 'Proof of payment'),
                          const SizedBox(height: 2),
                          Text(
                            'Add the transaction ID from your SMS or receipt, a screenshot, or both.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          TextFormField(
                            controller: _transactionId,
                            enabled: !_submitting,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9_-]'),
                              ),
                              LengthLimitingTextInputFormatter(64),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Transaction ID',
                              prefixIcon: Icon(LucideIcons.hash, size: 18),
                            ),
                          ),
                          const SizedBox(height: NatiSpacing.sm),
                          _ScreenshotPicker(
                            screenshot: _screenshot,
                            enabled: !_submitting,
                            onPick: _pickScreenshot,
                            onRemove: () => setState(() => _screenshot = null),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: NatiSpacing.md),
                            Container(
                              padding: const EdgeInsets.all(NatiSpacing.sm),
                              decoration: BoxDecoration(
                                color: colors.dangerTint,
                                borderRadius: NatiRadii.borderSm,
                              ),
                              child: Text(
                                _error!,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.onDangerTint,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: NatiSpacing.lg),
                          NatiButton(
                            label: 'Submit Deposit',
                            icon: LucideIcons.send,
                            isLoading: _submitting,
                            onPressed: () => _submit(wallet),
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          Text(
                            'Your balance updates after we confirm the money arrived.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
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

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.number, required this.title});

  final int number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.inkDark,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: textTheme.labelSmall?.copyWith(
              color: colors.onInkDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: NatiSpacing.xs),
        Text(title, style: textTheme.titleMedium),
      ],
    );
  }
}

class _ChannelOption extends StatelessWidget {
  const _ChannelOption({
    required this.account,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final DepositAccount account;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: account.channel.title,
      excludeSemantics: true,
      child: NatiCard(
        onTap: enabled ? onTap : null,
        elevated: false,
        backgroundColor: selected ? colors.accentTint : colors.surface,
        borderColor: selected ? colors.accent : colors.border,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Icon(
              account.channel == DepositChannel.telebirr
                  ? LucideIcons.smartphone
                  : LucideIcons.landmark,
              size: 18,
              color: selected ? colors.onAccentTint : colors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              account.channel.title,
              style: textTheme.labelLarge?.copyWith(
                color: selected ? colors.onAccentTint : colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account});

  final DepositAccount account;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final numberLabel = account.channel == DepositChannel.telebirr
        ? 'Telebirr number'
        : 'CBE account number';
    return NatiCard(
      elevated: false,
      backgroundColor: colors.surfaceMuted,
      padding: const EdgeInsets.fromLTRB(NatiSpacing.sm, 10, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  numberLabel,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  account.accountNumber,
                  style: NatiTypography.tabular(
                    textTheme.titleLarge!.copyWith(letterSpacing: 0.5),
                  ),
                ),
                if (account.accountName != null)
                  Text(account.accountName!, style: textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy number',
            icon: const Icon(LucideIcons.copy, size: 20),
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: account.accountNumber),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('$numberLabel copied')));
            },
          ),
        ],
      ),
    );
  }
}

class _ScreenshotPicker extends StatelessWidget {
  const _ScreenshotPicker({
    required this.screenshot,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
  });

  final DepositScreenshot? screenshot;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final shot = screenshot;
    if (shot == null) {
      return OutlinedButton.icon(
        onPressed: enabled ? onPick : null,
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const Icon(LucideIcons.imagePlus, size: 18),
        label: const Text('Add screenshot'),
      );
    }
    return NatiCard(
      elevated: false,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: NatiRadii.borderSm,
            child: Image.memory(
              shot.bytes,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              semanticLabel: 'Transfer screenshot',
            ),
          ),
          const SizedBox(width: NatiSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Screenshot added', style: textTheme.labelLarge),
                Text(
                  '${(shot.bytes.length / 1024).round()} KB',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: enabled ? onPick : null,
            child: const Text('Change'),
          ),
          IconButton(
            tooltip: 'Remove screenshot',
            onPressed: enabled ? onRemove : null,
            icon: const Icon(LucideIcons.x, size: 18),
          ),
        ],
      ),
    );
  }
}
