import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

/// Safe-area-aware modal bottom sheet with an explicit header and close action.
Future<T?> showNatiBottomSheet<T>({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  String? subtitle,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.natiColors;
      final textTheme = Theme.of(sheetContext).textTheme;

      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: NatiSpacing.md,
            right: NatiSpacing.md,
            top: NatiSpacing.sm,
            bottom:
                MediaQuery.viewInsetsOf(sheetContext).bottom + NatiSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderStrong,
                      borderRadius: NatiRadii.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: NatiSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: textTheme.titleLarge),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(subtitle, style: textTheme.bodyMedium),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        LucideIcons.x,
                        size: NatiIconSizes.md,
                        color: colors.textSecondary,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: NatiSpacing.md),
                builder(sheetContext),
              ],
            ),
          ),
        ),
      );
    },
  );
}
