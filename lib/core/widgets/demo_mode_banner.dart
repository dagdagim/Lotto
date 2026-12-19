import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';

/// Transparent indicator surfaced whenever the app runs against local
/// development/demo repositories instead of live production APIs.
class DemoModeBanner extends StatelessWidget {
  const DemoModeBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: NatiSpacing.sm,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: colors.amberTint,
        borderRadius: NatiRadii.borderSm,
        border: Border.all(color: colors.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              LucideIcons.flaskConical,
              size: 16,
              color: colors.onAmberTint,
            ),
          ),
          const SizedBox(width: NatiSpacing.xs),
          Expanded(
            child: Text(
              'Demo Environment: Sample Ethiopian auctions and simulated server-verified payment flows are active.',
              style: textTheme.labelSmall?.copyWith(
                color: colors.onAmberTint,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
