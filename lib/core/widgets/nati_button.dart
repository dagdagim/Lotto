import 'package:material_ui/material_ui.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

enum NatiButtonVariant {
  primary,
  cobalt,
  secondary,
  outline,
  ghost,
  danger,
  inverse,
}

/// Accessible capsule button built on Obsidian Ink / Royal Cobalt / Crimson
/// design tokens with tactile spring press feedback.
class NatiButton extends StatelessWidget {
  const NatiButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NatiButtonVariant.primary,
    this.icon,
    this.trailingText,
    this.isLoading = false,
    this.fullWidth = true,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final NatiButtonVariant variant;
  final IconData? icon;
  final String? trailingText;
  final bool isLoading;
  final bool fullWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null && !isLoading;

    final Color background;
    final Color foreground;
    final BorderSide side;

    switch (variant) {
      case NatiButtonVariant.primary:
        background = isDark ? colors.textPrimary : colors.inkDark;
        foreground = isDark ? colors.background : Colors.white;
        side = BorderSide.none;
      case NatiButtonVariant.cobalt:
        background = colors.accent;
        foreground = Colors.white;
        side = BorderSide.none;
      case NatiButtonVariant.secondary:
        background = colors.success;
        foreground = Colors.white;
        side = BorderSide.none;
      case NatiButtonVariant.inverse:
        background = Colors.white;
        foreground = const Color(0xFF0B1220);
        side = BorderSide.none;
      case NatiButtonVariant.outline:
        background = colors.surface;
        foreground = colors.textPrimary;
        side = BorderSide(color: colors.borderStrong, width: 1.2);
      case NatiButtonVariant.ghost:
        background = Colors.transparent;
        foreground = colors.accentText;
        side = BorderSide.none;
      case NatiButtonVariant.danger:
        background = colors.danger;
        foreground = Colors.white;
        side = BorderSide.none;
    }

    final effectiveBg = enabled
        ? background
        : background == Colors.transparent
        ? Colors.transparent
        : colors.surfaceMuted;
    final effectiveFg = enabled ? foreground : colors.textTertiary;

    final child = AnimatedSwitcher(
      duration: NatiMotion.effectiveDuration(context, NatiMotion.fast),
      child: isLoading
          ? SizedBox(
              key: const ValueKey('loading'),
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(effectiveFg),
              ),
            )
          : trailingText != null
          ? Row(
              key: const ValueKey('split_content'),
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: effectiveFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: NatiSpacing.sm),
                Text(
                  trailingText!,
                  style: textTheme.labelLarge?.copyWith(
                    color: effectiveFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          : Row(
              key: const ValueKey('content'),
              mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: NatiIconSizes.sm, color: effectiveFg),
                  const SizedBox(width: NatiSpacing.xs),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: effectiveFg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
    );

    final button = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
      child: SizedBox(
        width: fullWidth ? double.infinity : null,
        child: Material(
          color: effectiveBg,
          shape: RoundedRectangleBorder(
            borderRadius: NatiRadii.borderPill,
            side: enabled
                ? side
                : side == BorderSide.none
                ? BorderSide.none
                : BorderSide(color: colors.border, width: 1),
          ),
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: NatiRadii.borderPill,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NatiSpacing.lg,
                vertical: 14,
              ),
              child: Center(
                heightFactor: 1.0,
                widthFactor: fullWidth ? null : 1.0,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      child: button,
    );
  }
}
