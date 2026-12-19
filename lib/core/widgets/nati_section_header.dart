import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_typography.dart';

/// Catalogue section header: optional small-caps eyebrow, serif title with an
/// optional inline tag, and a quiet text action on the right.
class NatiSectionHeader extends StatelessWidget {
  const NatiSectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.tag,
    this.tagIcon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final String? tag;
  final IconData? tagIcon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  style: NatiTypography.eyebrow(color: colors.textTertiary),
                ),
                const SizedBox(height: 4),
              ],
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text(
                    title,
                    style: NatiTypography.serif(
                      fontSize: 28,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (tag != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (tagIcon != null) ...[
                            Icon(tagIcon, size: 12, color: colors.amberText),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            tag!.toUpperCase(),
                            style: NatiTypography.eyebrow(
                              color: colors.amberText,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          Semantics(
            button: true,
            label: '$actionLabel: $title',
            excludeSemantics: true,
            child: InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        actionLabel!,
                        style: textTheme.labelLarge?.copyWith(
                          color: colors.textPrimary,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 1),
                        child: Icon(
                          LucideIcons.arrowRight,
                          size: 15,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
