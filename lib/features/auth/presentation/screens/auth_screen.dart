import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import '../../../../core/widgets/nati_brand_mark.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_text_field.dart';
import '../providers/auth_controller.dart';

enum _AuthMethodTab { phoneOtp, email }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialSignIn = true});

  final bool initialSignIn;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _phoneFormKey = GlobalKey<FormState>();
  final _emailFormKey = GlobalKey<FormState>();

  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _registerPhoneController = TextEditingController();

  _AuthMethodTab _selectedTab = _AuthMethodTab.phoneOtp;
  late bool _isRegisterMode;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = !widget.initialSignIn;
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    _registerPhoneController.dispose();
    super.dispose();
  }

  Future<void> _submitPhoneOtp() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_phoneFormKey.currentState!.validate()) return;

    final normalized = EtbFormatter.normalizeEthiopianPhone(
      _phoneController.text,
    );
    if (normalized == null) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .requestPhoneOtp(normalized);
    if (ok && mounted) {
      context.push('/auth/otp?phone=${Uri.encodeComponent(normalized)}');
    }
  }

  Future<void> _submitEmailAuth() async {
    ref.read(authControllerProvider.notifier).clearError();
    if (!_emailFormKey.currentState!.validate()) return;

    final controller = ref.read(authControllerProvider.notifier);
    final bool ok;
    if (_isRegisterMode) {
      ok = await controller.registerAccount(
        fullName: _fullNameController.text,
        phoneE164: _registerPhoneController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      ok = await controller.signInWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (ok && mounted) {
      context.go('/home');
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .signInWithGoogle();
    if (ok && mounted) {
      context.go('/home');
    }
  }

  Future<void> _handleDemoLogin() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .enterDemoAccount();
    if (ok && mounted) {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final authState = ref.watch(authControllerProvider);
    final config = ref.watch(appConfigProvider);

    return Scaffold(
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
                vertical: NatiSpacing.lg,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth > 520 ? 520 : maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const NatiBrandMark(size: 44),
                          const SizedBox(width: NatiSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome to Nati Lotto',
                                  style: textTheme.headlineMedium,
                                ),
                                Text(
                                  'Sign in with +251 mobile or email',
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      if (authState.failure != null) ...[
                        Semantics(
                          liveRegion: true,
                          child: NatiCard(
                            elevated: false,
                            backgroundColor: colors.dangerTint,
                            borderColor: colors.danger.withValues(alpha: 0.35),
                            padding: const EdgeInsets.all(NatiSpacing.sm),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  LucideIcons.triangleAlert,
                                  size: NatiIconSizes.md,
                                  color: colors.dangerText,
                                ),
                                const SizedBox(width: NatiSpacing.xs),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        authState.failure!.message,
                                        style: textTheme.labelLarge?.copyWith(
                                          color: colors.onDangerTint,
                                        ),
                                      ),
                                      if (authState.failure!.recoveryHint !=
                                          null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          authState.failure!.recoveryHint!,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: colors.onDangerTint,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: NatiSpacing.md),
                      ],
                      NatiCard(
                        padding: const EdgeInsets.all(4),
                        elevated: false,
                        borderRadius: NatiRadii.borderPill,
                        backgroundColor: colors.surfaceMuted,
                        child: Row(
                          children: [
                            Expanded(
                              child: _TabPill(
                                label: 'Phone (+251)',
                                icon: LucideIcons.smartphone,
                                selected:
                                    _selectedTab == _AuthMethodTab.phoneOtp,
                                onTap: () => setState(() {
                                  _selectedTab = _AuthMethodTab.phoneOtp;
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearError();
                                }),
                              ),
                            ),
                            Expanded(
                              child: _TabPill(
                                label: 'Email',
                                icon: LucideIcons.mail,
                                selected: _selectedTab == _AuthMethodTab.email,
                                onTap: () => setState(() {
                                  _selectedTab = _AuthMethodTab.email;
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearError();
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      if (_selectedTab == _AuthMethodTab.phoneOtp)
                        Form(
                          key: _phoneFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              NatiTextField(
                                controller: _phoneController,
                                label: 'Ethiopian Mobile Number',
                                hintText: '91 234 5678',
                                helperText: '9 digits starting with 9 or 7',
                                prefixIcon: LucideIcons.phone,
                                prefixText: '${AuctionRules.countryDialCode} ',
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [
                                  AutofillHints.telephoneNumberNational,
                                ],
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9+\s\-]'),
                                  ),
                                ],
                                validator: Validators.validateEthiopianPhone,
                                onFieldSubmitted: (_) => _submitPhoneOtp(),
                              ),
                              const SizedBox(height: NatiSpacing.lg),
                              NatiButton(
                                label: 'Continue with OTP',
                                icon: LucideIcons.arrowRight,
                                isLoading: authState.isBusy,
                                onPressed: _submitPhoneOtp,
                              ),
                            ],
                          ),
                        )
                      else
                        Form(
                          key: _emailFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_isRegisterMode) ...[
                                NatiTextField(
                                  controller: _fullNameController,
                                  label: 'Full Name',
                                  hintText: 'Abebe Kebede',
                                  prefixIcon: LucideIcons.user,
                                  autofillHints: const [AutofillHints.name],
                                  validator: Validators.validateFullName,
                                ),
                                const SizedBox(height: NatiSpacing.md),
                                NatiTextField(
                                  controller: _registerPhoneController,
                                  label: 'Ethiopian Phone Number',
                                  hintText: '91 234 5678',
                                  prefixIcon: LucideIcons.phone,
                                  prefixText:
                                      '${AuctionRules.countryDialCode} ',
                                  keyboardType: TextInputType.phone,
                                  validator: Validators.validateEthiopianPhone,
                                ),
                                const SizedBox(height: NatiSpacing.md),
                              ],
                              NatiTextField(
                                controller: _emailController,
                                label: 'Email Address',
                                hintText: 'name@example.et',
                                prefixIcon: LucideIcons.mail,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                validator: Validators.validateEmail,
                              ),
                              const SizedBox(height: NatiSpacing.md),
                              NatiTextField(
                                controller: _passwordController,
                                label: 'Password',
                                hintText: 'At least 8 characters',
                                prefixIcon: LucideIcons.lock,
                                obscureText: true,
                                autofillHints: _isRegisterMode
                                    ? const [AutofillHints.newPassword]
                                    : const [AutofillHints.password],
                                validator: Validators.validatePassword,
                                onFieldSubmitted: (_) => _submitEmailAuth(),
                              ),
                              if (!_isRegisterMode) ...[
                                const SizedBox(height: NatiSpacing.xs),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () =>
                                        context.push('/auth/forgot-password'),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      foregroundColor: colors.accentText,
                                    ),
                                    child: const Text('Forgot Password?'),
                                  ),
                                ),
                              ] else
                                const SizedBox(height: NatiSpacing.lg),
                              NatiButton(
                                label: _isRegisterMode
                                    ? 'Create Account'
                                    : 'Sign In',
                                icon: LucideIcons.arrowRight,
                                isLoading: authState.isBusy,
                                onPressed: _submitEmailAuth,
                              ),
                              const SizedBox(height: NatiSpacing.xs),
                              Center(
                                child: TextButton(
                                  onPressed: () => setState(
                                    () => _isRegisterMode = !_isRegisterMode,
                                  ),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    foregroundColor: colors.accentText,
                                  ),
                                  child: Text(
                                    _isRegisterMode
                                        ? 'Already have an account? Sign In'
                                        : 'New to Nati Lotto? Create an Account',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: NatiSpacing.lg),
                      Row(
                        children: [
                          Expanded(child: Divider(color: colors.border)),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NatiSpacing.sm,
                            ),
                            child: Text('OR', style: textTheme.labelSmall),
                          ),
                          Expanded(child: Divider(color: colors.border)),
                        ],
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiButton(
                        label: 'Continue with Google',
                        icon: LucideIcons.globe,
                        variant: NatiButtonVariant.outline,
                        isLoading: authState.isBusy,
                        onPressed: _handleGoogleSignIn,
                      ),
                      // Debug builds keep the shortcut against the dev server too
                      // (the seeded Dawit account).
                      if (config.useDemoData || kDebugMode) ...[
                        const SizedBox(height: NatiSpacing.sm),
                        NatiButton(
                          label: 'Quick Demo Preview (Dawit Tadesse)',
                          icon: LucideIcons.flaskConical,
                          variant: NatiButtonVariant.ghost,
                          onPressed: authState.isBusy ? null : _handleDemoLogin,
                        ),
                      ],
                      const SizedBox(height: NatiSpacing.lg),
                      Text(
                        '18+ in Ethiopia. Entry price is shown on each prize; outcomes are never guaranteed.',
                        style: textTheme.bodyMedium?.copyWith(fontSize: 12),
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

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Material(
          color: selected ? colors.surface : Colors.transparent,
          borderRadius: NatiRadii.borderPill,
          child: InkWell(
            onTap: onTap,
            borderRadius: NatiRadii.borderPill,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? colors.accentText : colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelLarge?.copyWith(
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
