import 'package:flutter/material.dart';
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

    final String headline;
    final String caption;
    if (nextIsFree) {
      headline = 'Your next ticket is FREE';
      caption =
          'You have $inCycle of $kFreeTicketEvery. Add one more ticket '
          'and it costs nothing.';
    } else if (inCycle == 0 && freeEarned > 0) {
      headline = freeEarned == 1
          ? 'You got a free ticket'
          : 'You got $freeEarned free tickets';
      caption =
          'Counting starts again: buy ${kFreeTicketEvery - 1} more and '
          'the ${kFreeTicketEvery}th is free.';
    } else {
      final paidLeft = kFreeTicketEvery - 1 - inCycle;
      headline = 'Every ${kFreeTicketEvery}th ticket is free';
      caption = inCycle == 0
          ? 'Buy ${kFreeTicketEvery - 1} tickets on this prize and the '
                '${kFreeTicketEvery}th is on us.'
          : '$inCycle of $kFreeTicketEvery bought · $paidLeft more, then your '
                'next ticket is free.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: nextIsFree ? colors.successTint : colors.amberTint,
        borderRadius: NatiRadii.borderMd,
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
              Icon(
                LucideIcons.gift,
                size: 18,
                color: nextIsFree ? colors.onSuccessTint : colors.onAmberTint,
              ),
              const SizedBox(width: NatiSpacing.xs),
              Expanded(
                child: Text(
                  headline,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 14,
                    color: nextIsFree
                        ? colors.onSuccessTint
                        : colors.onAmberTint,
                  ),
                ),
              ),
              Text(
                '$inCycle/$kFreeTicketEvery',
                style: textTheme.labelLarge?.copyWith(
                  color: nextIsFree ? colors.onSuccessTint : colors.onAmberTint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: '$inCycle of $kFreeTicketEvery tickets towards a free one',
            child: Row(
              children: [
                for (var i = 0; i < kFreeTicketEvery; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: i == kFreeTicketEvery - 1
                        ? _GiftSlot(highlight: nextIsFree)
                        : AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            height: 8,
                            decoration: BoxDecoration(
                              color: i < inCycle
                                  ? colors.amber
                                  : colors.surface.withValues(alpha: 0.9),
                              borderRadius: NatiRadii.borderPill,
                              border: Border.all(
                                color: colors.amber.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            caption,
            style: textTheme.bodySmall?.copyWith(
              color: nextIsFree ? colors.onSuccessTint : colors.onAmberTint,
            ),
          ),
        ],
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
      height: 18,
      decoration: BoxDecoration(
        color: highlight ? colors.success : colors.surface,
        borderRadius: NatiRadii.borderPill,
        border: Border.all(
          color: highlight ? colors.success : colors.amber,
          width: 1.2,
        ),
      ),
      child: Icon(
        LucideIcons.gift,
        size: 11,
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
