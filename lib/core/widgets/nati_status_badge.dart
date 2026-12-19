import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

enum NatiBadgeTone { neutral, dark, cobalt, success, warning, danger }

/// Accessible high-contrast status pill pairing vector icon + label.
class NatiStatusBadge extends StatelessWidget {
  const NatiStatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.compact = false,
  });

  final String label;
  final NatiBadgeTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    final Color bg;
    final Color fg;
    final IconData defaultIcon;

    switch (tone) {
      case NatiBadgeTone.neutral:
        bg = colors.surfaceMuted;
        fg = colors.textSecondary;
        defaultIcon = LucideIcons.info;
      case NatiBadgeTone.dark:
        bg = colors.inkDark;
        fg = colors.onInkDark;
        defaultIcon = LucideIcons.shieldCheck;
      case NatiBadgeTone.cobalt:
        bg = colors.accentTint;
        fg = colors.onAccentTint;
        defaultIcon = LucideIcons.sparkles;
      case NatiBadgeTone.success:
        bg = colors.successTint;
        fg = colors.onSuccessTint;
        defaultIcon = LucideIcons.circleCheck;
      case NatiBadgeTone.warning:
        bg = colors.amberTint;
        fg = colors.onAmberTint;
        defaultIcon = LucideIcons.clock;
      case NatiBadgeTone.danger:
        bg = colors.dangerTint;
        fg = colors.onDangerTint;
        defaultIcon = LucideIcons.triangleAlert;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: NatiRadii.borderPill),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? defaultIcon, size: compact ? 13 : 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: fg,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
