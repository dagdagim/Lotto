import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import 'nati_button.dart';
import 'nati_card.dart';

/// Clean, accessible empty or error state with vector icon and recovery action.
class NatiEmptyState extends StatelessWidget {
  const NatiEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  factory NatiEmptyState.error({
    Key? key,
    required String message,
    String title = 'Unable to load content',
    String actionLabel = 'Try Again',
    VoidCallback? onRetry,
  }) {
    return NatiEmptyState(
      key: key,
      icon: LucideIcons.circleAlert,
      title: title,
      message: message,
      actionLabel: onRetry != null ? actionLabel : null,
      onAction: onRetry,
      isError: true,
    );
  }

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return NatiCard(
      padding: const EdgeInsets.all(NatiSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isError ? colors.dangerTint : colors.accentTint,
              borderRadius: NatiRadii.borderSm,
            ),
            child: Icon(
              icon,
              size: NatiIconSizes.lg,
              color: isError ? colors.dangerText : colors.onAccentTint,
            ),
          ),
          const SizedBox(height: NatiSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: NatiSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: NatiSpacing.md),
            NatiButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: isError
                  ? NatiButtonVariant.primary
                  : NatiButtonVariant.outline,
              fullWidth: false,
            ),
          ],
        ],
      ),
    );
  }
}
