import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_text_field.dart';
import '../providers/auth_controller.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendPasswordReset(_emailController.text.trim());
    if (ok && mounted) {
      setState(() => _sent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(NatiSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _sent
                  ? NatiCard(
                      padding: const EdgeInsets.all(NatiSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: colors.successTint,
                              borderRadius: NatiRadii.borderSm,
                            ),
                            child: Icon(
                              LucideIcons.mailCheck,
                              color: colors.onSuccessTint,
                            ),
                          ),
                          const SizedBox(height: NatiSpacing.md),
                          Text(
                            'Recovery Link Sent',
                            style: textTheme.headlineMedium,
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          Text(
                            'If an account exists for ${_emailController.text.trim()}, instructions to reset your password have been sent.',
                            style: textTheme.bodyLarge,
                          ),
                          const SizedBox(height: NatiSpacing.lg),
                          NatiButton(
                            label: 'Return to Sign In',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    )
                  : Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Recover Account Access',
                            style: textTheme.headlineMedium,
                          ),
                          const SizedBox(height: NatiSpacing.xs),
                          Text(
                            'Enter the email linked to your Geez Bid profile to receive a secure reset link.',
                            style: textTheme.bodyLarge,
                          ),
                          const SizedBox(height: NatiSpacing.lg),
                          NatiTextField(
                            controller: _emailController,
                            label: 'Email Address',
                            hintText: 'name@example.et',
                            prefixIcon: LucideIcons.mail,
                            keyboardType: TextInputType.emailAddress,
                            validator: Validators.validateEmail,
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          const SizedBox(height: NatiSpacing.lg),
                          NatiButton(
                            label: 'Send Reset Instructions',
                            icon: LucideIcons.send,
                            isLoading: authState.isBusy,
                            onPressed: _submit,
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
