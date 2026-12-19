import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../domain/models/bid_entry.dart';

/// The prize's result on a settled bid card: its winning number in green, or
/// that it closed without one.
class WinningNumberStrip extends StatelessWidget {
  const WinningNumberStrip({super.key, required this.bid});

  final BidEntry bid;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final winning = bid.winningAmount;
    final isMine = bid.status == BidStatus.won;

    if (winning == null) {
      return _Strip(
        background: colors.surfaceMuted,
        foreground: colors.textSecondary,
        icon: LucideIcons.info,
        label: bid.status == BidStatus.closedNoWinner
            ? 'No winning number: no bid amount was unique'
            : 'Winning number pending',
      );
    }

    return Semantics(
      label:
          'Winning number ${winning.formattedWithCurrency}${isMine ? ', your bid' : ''}',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: colors.successTint,
          borderRadius: NatiRadii.borderXs,
        ),
        child: Row(
          children: [
            Icon(LucideIcons.trophy, size: 16, color: colors.success),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMine ? 'WINNING NUMBER • YOUR BID' : 'WINNING NUMBER',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSuccessTint,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Text(
              winning.formattedWithCurrency,
              style: NatiTypography.tabular(
                textTheme.titleMedium!.copyWith(
                  color: colors.successText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.label,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: NatiRadii.borderXs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
