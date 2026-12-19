import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_text_field.dart';
import '../../../../core/widgets/nati_logo_loader.dart';
import '../providers/auth_controller.dart';

class CompletePhoneProfileScreen extends ConsumerStatefulWidget {
  const CompletePhoneProfileScreen({super.key});

  @override
  ConsumerState<CompletePhoneProfileScreen> createState() =>
      _CompletePhoneProfileScreenState();
}

class _CompletePhoneProfileScreenState
    extends ConsumerState<CompletePhoneProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _nameController = TextEditingController(
      text: user?.needsProfileCompletion == true ? '' : user?.fullName ?? '',
    );
    _emailController = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String? _validateOptionalEmail(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    return Validators.validateEmail(value);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    ref.read(authControllerProvider.notifier).clearError();
    if (!_formKey.currentState!.validate()) return;

    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      context.go('/auth');
      return;
    }

    final email = _emailController.text.trim();
    setState(() => _isSaving = true);
    final bool saved;
    try {
      saved = await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            user.copyWith(
              fullName: _nameController.text.trim(),
              email: email.isEmpty ? null : email,
            ),
          );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
    if (saved && mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;

    if (user == null) {
      return const Scaffold(body: NatiPageLoader());
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Finish your profile')),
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
                    Text('Tell us your name', style: textTheme.headlineMedium),
                    const SizedBox(height: NatiSpacing.xs),
                    Text(
                      'Your phone number is your sign-in contact. Adding an email is optional.',
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(height: NatiSpacing.md),
                    NatiCard(
                      elevated: false,
                      backgroundColor: colors.surfaceMuted,
                      child: Row(
                        children: [
                          Icon(LucideIcons.phone, color: colors.textSecondary),
                          const SizedBox(width: NatiSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Phone number',
                                  style: textTheme.labelMedium,
                                ),
                                Text(
                                  EtbFormatter.formatEthiopianPhoneDisplay(
                                    user.phoneE164,
                                  ),
                                  style: textTheme.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: NatiSpacing.md),
                    NatiTextField(
                      controller: _nameController,
                      label: 'Full Name',
                      hintText: 'Abebe Kebede',
                      prefixIcon: LucideIcons.user,
                      autofillHints: const [AutofillHints.name],
                      validator: Validators.validateFullName,
                    ),
                    const SizedBox(height: NatiSpacing.md),
                    NatiTextField(
                      controller: _emailController,
                      label: 'Email Address (optional)',
                      hintText: 'name@example.et',
                      prefixIcon: LucideIcons.mail,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: _validateOptionalEmail,
                    ),
                    if (auth.failure != null) ...[
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        elevated: false,
                        backgroundColor: colors.dangerTint,
                        borderColor: colors.danger.withValues(alpha: 0.35),
                        child: Text(
                          auth.failure!.message,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onDangerTint,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: NatiSpacing.lg),
                    NatiButton(
                      label: 'Save and Continue',
                      icon: LucideIcons.arrowRight,
                      isLoading: auth.isBusy || _isSaving,
                      onPressed: _save,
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
