import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../theme/nati_typography.dart';
import '../utils/etb_formatter.dart';

/// Compact live countdown pill using tabular figures.
class NatiCountdownPill extends StatefulWidget {
  const NatiCountdownPill({
    super.key,
    required this.closesAt,
    this.isDarkBackground = false,
    this.upcomingOpensAt,
  });

  final DateTime closesAt;
  final DateTime? upcomingOpensAt;
  final bool isDarkBackground;

  @override
  State<NatiCountdownPill> createState() => _NatiCountdownPillState();
}

class _NatiCountdownPillState extends State<NatiCountdownPill> {
  Timer? _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    final isUpcoming =
        widget.upcomingOpensAt != null && widget.upcomingOpensAt!.isAfter(_now);
    final target = isUpcoming ? widget.upcomingOpensAt! : widget.closesAt;
    final remaining = target.difference(_now);
    final isUrgent =
        !isUpcoming &&
        remaining > Duration.zero &&
        remaining <= const Duration(hours: 6);

    final Color bg;
    final Color fg;

    if (widget.isDarkBackground) {
      bg = Colors.white.withValues(alpha: 0.14);
      fg = isUrgent ? colors.amber : colors.onInkDark;
    } else if (isUpcoming) {
      bg = colors.accentTint;
      fg = colors.onAccentTint;
    } else if (isUrgent) {
      bg = colors.amberTint;
      fg = colors.onAmberTint;
    } else {
      bg = colors.surfaceMuted;
      fg = colors.textPrimary;
    }

    final prefix = isUpcoming ? 'Opens ' : '';
    final text = '$prefix${EtbFormatter.formatCountdown(remaining)}';

    return Semantics(
      label: isUpcoming
          ? 'Auction opens in ${EtbFormatter.formatCountdown(remaining)}'
          : 'Time remaining ${EtbFormatter.formatCountdown(remaining)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: NatiRadii.borderPill,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.clock, size: 12.5, color: fg),
            const SizedBox(width: 4),
            Text(
              text,
              style: NatiTypography.tabular(
                textTheme.labelSmall!.copyWith(
                  color: fg,
                  fontSize: 11.5,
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
