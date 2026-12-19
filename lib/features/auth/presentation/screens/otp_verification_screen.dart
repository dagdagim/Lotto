import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/auction_rules.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_text_field.dart';
import '../providers/auth_controller.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({super.key, required this.phoneE164});

  final String phoneE164;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  Timer? _cooldownTimer;
  int _secondsRemaining = AuctionRules.otpResendCooldown.inSeconds;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(
      () => _secondsRemaining = AuctionRules.otpResendCooldown.inSeconds,
    );
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .verifyPhoneOtp(
          phoneE164: widget.phoneE164,
          otpCode: _otpController.text.trim(),
        );
    if (ok && mounted) {
      final user = ref.read(authControllerProvider).user;
      context.go(
        user?.needsProfileCompletion == true
            ? '/auth/complete-profile'
            : '/home',
      );
    }
  }

  Future<void> _resend() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .requestPhoneOtp(widget.phoneE164);
    if (ok && mounted) {
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification code resent.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final authState = ref.watch(authControllerProvider);
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Mobile Number')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NatiSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enter 6-digit verification code',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: NatiSpacing.xs),
                    Text(
                      'We sent an SMS code to ${EtbFormatter.formatEthiopianPhoneDisplay(widget.phoneE164)}.',
                      style: textTheme.bodyLarge,
                    ),
                    if (config.useDemoData) ...[
                      const SizedBox(height: NatiSpacing.sm),
                      NatiCard(
                        elevated: false,
                        backgroundColor: colors.accentTint,
                        borderColor: colors.accent.withValues(alpha: 0.25),
                        padding: const EdgeInsets.all(NatiSpacing.sm),
                        child: Text(
                          'Demo OTP: enter any 6 digits (e.g. 123456), or 000000 for invalid-code test.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onAccentTint,
                          ),
                        ),
                      ),
                    ],
                    if (authState.failure != null) ...[
                      const SizedBox(height: NatiSpacing.md),
                      Semantics(
                        liveRegion: true,
                        child: NatiCard(
                          elevated: false,
                          backgroundColor: colors.dangerTint,
                          borderColor: colors.danger.withValues(alpha: 0.35),
                          padding: const EdgeInsets.all(NatiSpacing.sm),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.triangleAlert,
                                size: NatiIconSizes.md,
                                color: colors.dangerText,
                              ),
                              const SizedBox(width: NatiSpacing.xs),
                              Expanded(
                                child: Text(
                                  authState.failure!.message,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.onDangerTint,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: NatiSpacing.lg),
                    NatiTextField(
                      controller: _otpController,
                      label: 'Verification Code',
                      hintText: '123456',
                      helperText: 'You can paste the 6-digit code from SMS.',
                      prefixIcon: LucideIcons.shieldCheck,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      validator: Validators.validateOtp,
                      onFieldSubmitted: (_) => _verify(),
                    ),
                    const SizedBox(height: NatiSpacing.lg),
                    NatiButton(
                      label: 'Verify & Continue',
                      icon: LucideIcons.circleCheck,
                      isLoading: authState.isBusy,
                      onPressed: _verify,
                    ),
                    const SizedBox(height: NatiSpacing.sm),
                    Center(
                      child: _secondsRemaining > 0
                          ? Padding(
                              padding: const EdgeInsets.all(NatiSpacing.sm),
                              child: Text(
                                'Resend code in ${_secondsRemaining}s',
                                style: textTheme.bodyMedium,
                              ),
                            )
                          : TextButton(
                              onPressed: authState.isBusy ? null : _resend,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: colors.accentText,
                              ),
                              child: const Text('Resend SMS Code'),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
