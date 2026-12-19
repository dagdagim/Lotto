import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/utils/etb_formatter.dart';
import '../../../../core/widgets/nati_bottom_sheet.dart';
import '../../../../core/widgets/nati_button.dart';
import '../../../../core/widgets/nati_card.dart';
import '../../../../core/widgets/nati_status_badge.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../../core/push/push_gate.dart';
import '../../../../core/update/app_update.dart';
import '../../../wallet/domain/models/wallet.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Log Out of Geez Bid?'),
        content: const Text(
          'Your active bids and tickets remain safely stored on the server. You can sign back in anytime.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) {
        context.go('/auth');
      }
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final colors = context.natiColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Your Account?'),
        content: const Text(
          'This permanently closes your Geez Bid profile. Any active auction tickets already verified will finish settlement before final anonymization.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Keep Account'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete Account'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).deleteAccount();
      if (context.mounted) {
        context.go('/auth');
      }
    }
  }

  void _openKycSheet(BuildContext context, WidgetRef ref, UserProfile user) {
    showNatiBottomSheet<void>(
      context: context,
      title: 'Identity & Prize Claim Verification',
      subtitle: 'Required before collecting high-value prizes in Ethiopia',
      builder: (sheetCtx) {
        final textTheme = Theme.of(sheetCtx).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Current Status: ${user.kycStatus.label}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: NatiSpacing.xs),
            Text(
              'To comply with Ethiopian prize distribution safeguards, winning accounts verify National ID (Fayda) or Passport prior to prize handover.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: NatiSpacing.md),
            if (user.kycStatus != KycVerificationStatus.verified)
              NatiButton(
                label: 'Submit Demo ID Verification',
                icon: LucideIcons.shieldCheck,
                onPressed: () {
                  ref
                      .read(authControllerProvider.notifier)
                      .updateProfile(
                        user.copyWith(
                          kycStatus: KycVerificationStatus.verified,
                        ),
                      );
                  Navigator.of(sheetCtx).pop();
                },
              )
            else
              NatiButton(
                label: 'Close',
                variant: NatiButtonVariant.outline,
                onPressed: () => Navigator.of(sheetCtx).pop(),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final user =
        auth.user ??
        const UserProfile(
          id: 'guest',
          fullName: 'Guest Member',
          phoneE164: '+251911000000',
        );

    final prefs = user.notificationPreferences;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPad = NatiSpacing.pageHorizontalPadding(
              constraints.maxWidth,
            );
            final maxWidth = NatiSpacing.maxContentWidth(constraints.maxWidth);

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                NatiSpacing.md,
                horizontalPad,
                108,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: maxWidth > 720 ? 720 : maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Profile', style: textTheme.displayLarge),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        backgroundColor: colors.inkDark,
                        borderColor: colors.inkDark,
                        child: Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: colors.accent,
                                borderRadius: NatiRadii.borderMd,
                              ),
                              child: Center(
                                child: Text(
                                  user.initials,
                                  style: textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: NatiSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.fullName,
                                    style: textTheme.titleLarge?.copyWith(
                                      color: colors.onInkDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    EtbFormatter.formatEthiopianPhoneDisplay(
                                      user.phoneE164,
                                    ),
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.onInkDark.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                  if (user.email != null)
                                    Text(
                                      user.email!,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.onInkDark.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verification Status',
                              style: textTheme.titleLarge,
                            ),
                            const SizedBox(height: NatiSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Phone (+251)',
                                    style: textTheme.bodyLarge,
                                  ),
                                ),
                                NatiStatusBadge(
                                  label: user.phoneVerified
                                      ? 'VERIFIED'
                                      : 'PENDING OTP',
                                  tone: user.phoneVerified
                                      ? NatiBadgeTone.success
                                      : NatiBadgeTone.warning,
                                  icon: user.phoneVerified
                                      ? LucideIcons.circleCheck
                                      : LucideIcons.clock,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: NatiSpacing.sm),
                            Divider(color: colors.border),
                            const SizedBox(height: NatiSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Identity (KYC)',
                                        style: textTheme.bodyLarge,
                                      ),
                                      Text(
                                        'Required for prize handover',
                                        style: textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () =>
                                      _openKycSheet(context, ref, user),
                                  borderRadius: NatiRadii.borderPill,
                                  child: NatiStatusBadge(
                                    label: user.kycStatus.label.toUpperCase(),
                                    tone:
                                        user.kycStatus ==
                                            KycVerificationStatus.verified
                                        ? NatiBadgeTone.success
                                        : NatiBadgeTone.warning,
                                    icon: LucideIcons.idCard,
                                    compact: true,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _ProfileActionTile(
                              icon: LucideIcons.wallet,
                              title: 'Geez Wallet',
                              subtitle: switch (ref
                                  .watch(walletProvider)
                                  .valueOrNull) {
                                final w? =>
                                  'Balance ${formatEtb(w.balanceEtb)} ETB · Add money',
                                null => 'Add money by Telebirr or CBE',
                              },
                              onTap: () => context.push('/wallet'),
                            ),
                            Divider(color: colors.border),
                            _ProfileActionTile(
                              icon: LucideIcons.receipt,
                              title: 'Payment History & Receipts',
                              subtitle: 'Wallet, Telebirr & CBE receipts',
                              onTap: () => context.push('/profile/payments'),
                            ),
                            Divider(color: colors.border),
                            _ProfileActionTile(
                              icon: LucideIcons.trophy,
                              title: 'Official Winners',
                              subtitle: 'Audited auction outcomes',
                              onTap: () => context.push('/winners'),
                            ),
                            Divider(color: colors.border),
                            _ProfileActionTile(
                              icon: LucideIcons.lifeBuoy,
                              title: 'Help & Support',
                              subtitle: 'FAQs & payment support',
                              onTap: () => context.push('/support'),
                            ),
                            Divider(color: colors.border),
                            const AppVersionTile(),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Preferences', style: textTheme.titleLarge),
                            const SizedBox(height: NatiSpacing.xs),
                            const PushPermissionTile(),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Dark Appearance'),
                              subtitle: const Text('Light or dark theme'),
                              value: themeMode == ThemeMode.dark,
                              onChanged: (isDark) async {
                                final next = isDark
                                    ? ThemeMode.dark
                                    : ThemeMode.light;
                                ref.read(themeModeProvider.notifier).state =
                                    next;
                                await ref
                                    .read(sharedPreferencesProvider)
                                    .setString(
                                      'nati_theme_mode',
                                      isDark ? 'dark' : 'light',
                                    );
                              },
                            ),
                            Divider(color: colors.border),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Bid Status Alerts'),
                              subtitle: const Text(
                                'Alert if a unique bid becomes duplicate',
                              ),
                              value: prefs.bidStatusAlerts,
                              onChanged: (v) {
                                ref
                                    .read(authControllerProvider.notifier)
                                    .updateProfile(
                                      user.copyWith(
                                        notificationPreferences: prefs.copyWith(
                                          bidStatusAlerts: v,
                                        ),
                                      ),
                                    );
                              },
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Auction Closing Reminders'),
                              subtitle: const Text(
                                '2 days, 1 day, 10 hours, 1 hour and 30 seconds before a prize closes',
                              ),
                              value: prefs.closingSoonAlerts,
                              onChanged: (v) {
                                ref
                                    .read(authControllerProvider.notifier)
                                    .updateProfile(
                                      user.copyWith(
                                        notificationPreferences: prefs.copyWith(
                                          closingSoonAlerts: v,
                                        ),
                                      ),
                                    );
                              },
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Public Winner Initials Consent',
                              ),
                              subtitle: const Text(
                                'Allow showing initials and city if you win',
                              ),
                              value: user.winnerPublicConsent,
                              onChanged: (v) {
                                ref
                                    .read(authControllerProvider.notifier)
                                    .updateProfile(
                                      user.copyWith(winnerPublicConsent: v),
                                    );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
                      NatiCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _ProfileActionTile(
                              icon: LucideIcons.fileText,
                              title: 'Terms & Conditions',
                              onTap: () => context.push('/profile/terms'),
                            ),
                            Divider(color: colors.border),
                            _ProfileActionTile(
                              icon: LucideIcons.shield,
                              title: 'Privacy Policy',
                              onTap: () => context.push('/profile/privacy'),
                            ),
                            Divider(color: colors.border),
                            _ProfileActionTile(
                              icon: LucideIcons.codeXml,
                              title: 'Developer: $developerName',
                              subtitle:
                                  'See more of my work at dagiapps.pro.et',
                              trailing: LucideIcons.externalLink,
                              onTap: () => _openDeveloperSite(context),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.xl),
                      NatiButton(
                        label: 'Log Out',
                        icon: LucideIcons.logOut,
                        variant: NatiButtonVariant.outline,
                        onPressed: () => _confirmLogout(context, ref),
                      ),
                      const SizedBox(height: NatiSpacing.sm),
                      NatiButton(
                        label: 'Delete Account',
                        icon: LucideIcons.trash2,
                        variant: NatiButtonVariant.danger,
                        onPressed: () => _confirmDeleteAccount(context, ref),
                      ),
                      const SizedBox(height: NatiSpacing.lg),
                      Center(
                        child: TextButton(
                          onPressed: () => _openDeveloperSite(context),
                          child: Text(
                            'Developed by $developerName · dagiapps.pro.et',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: NatiSpacing.md),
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

const developerName = 'Dagim Bekele';
final developerSite = Uri.parse('https://dagiapps.pro.et/');

Future<void> _openDeveloperSite(BuildContext context) async {
  final opened = await launchUrl(
    developerSite,
    mode: LaunchMode.externalApplication,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open dagiapps.pro.et')),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  const _ProfileActionTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing = LucideIcons.chevronRight,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final IconData trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      minVerticalPadding: 14,
      leading: Icon(icon, size: 20, color: colors.accentText),
      title: Text(title, style: textTheme.titleMedium),
      subtitle: subtitle != null
          ? Text(subtitle!, style: textTheme.bodyMedium)
          : null,
      trailing: Icon(trailing, size: 18, color: colors.textTertiary),
      onTap: onTap,
    );
  }
}
