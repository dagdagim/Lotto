import 'package:material_ui/material_ui.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

/// Soft editorial floating surface card with generous corners and optional
/// ambient shadow instead of heavy borders.
class NatiCard extends StatelessWidget {
  const NatiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(NatiSpacing.md),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = NatiRadii.borderMd,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final BorderRadius borderRadius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final brightness = Theme.of(context).brightness;
    final showBorder =
        borderColor != null || brightness == Brightness.dark || !elevated;

    final content = Padding(padding: padding, child: child);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: elevated && backgroundColor == null
            ? NatiElevation.softCard(brightness)
            : null,
      ),
      child: Material(
        color: backgroundColor ?? colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: showBorder
              ? BorderSide(color: borderColor ?? colors.border, width: 1)
              : BorderSide(
                  color: colors.border.withValues(alpha: 0.7),
                  width: 1,
                ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
      ),
    );
  }
}
