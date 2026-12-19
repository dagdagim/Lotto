import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/free_ticket_rule.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';

/// "Every 10th ticket is free": how far the member is towards the next free
/// ticket on one prize. [owned] is how many tickets they already hold there.
class FreeTicketProgress extends StatelessWidget {
  const FreeTicketProgress({super.key, required this.owned});

  final int owned;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final inCycle = owned % kFreeTicketEvery;
    final freeEarned = owned ~/ kFreeTicketEvery;
    final nextIsFree = inCycle == kFreeTicketEvery - 1;
    final ink = nextIsFree ? colors.onSuccessTint : colors.onAmberTint;

    final headline = nextIsFree
        ? 'Your next ticket is FREE'
        : inCycle == 0 && freeEarned > 0
        ? 'Free ticket earned · counting again'
        : 'Every ${kFreeTicketEvery}th ticket is free';

    return Semantics(
      label:
          '$headline. $inCycle of $kFreeTicketEvery tickets towards a free one.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          color: nextIsFree ? colors.successTint : colors.amberTint,
          borderRadius: NatiRadii.borderSm,
          border: Border.all(
            color: (nextIsFree ? colors.success : colors.amber).withValues(
              alpha: 0.35,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(LucideIcons.gift, size: 14, color: ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                ),
                Text(
                  '$inCycle/$kFreeTicketEvery',
                  style: textTheme.labelMedium?.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                for (var i = 0; i < kFreeTicketEvery; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: i == kFreeTicketEvery - 1
                        ? _GiftSlot(highlight: nextIsFree)
                        : AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: 5,
                            decoration: BoxDecoration(
                              color: i < inCycle
                                  ? colors.amber
                                  : colors.surface.withValues(alpha: 0.9),
                              borderRadius: NatiRadii.borderPill,
                              border: Border.all(
                                color: colors.amber.withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftSlot extends StatelessWidget {
  const _GiftSlot({required this.highlight});

  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    return Container(
      height: 12,
      decoration: BoxDecoration(
        color: highlight ? colors.success : colors.surface,
        borderRadius: NatiRadii.borderPill,
        border: Border.all(
          color: highlight ? colors.success : colors.amber,
          width: 1,
        ),
      ),
      child: Icon(
        LucideIcons.gift,
        size: 8,
        color: highlight ? colors.surface : colors.amberText,
      ),
    );
  }
}

/// Small "FREE" tag for a ticket that cost nothing.
class FreeTicketChip extends StatelessWidget {
  const FreeTicketChip({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.successTint,
        borderRadius: NatiRadii.borderPill,
        border: Border.all(color: colors.success.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.gift, size: 11, color: colors.onSuccessTint),
          const SizedBox(width: 3),
          Text(
            'FREE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onSuccessTint,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
