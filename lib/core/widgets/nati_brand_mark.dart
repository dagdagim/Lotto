import 'package:material_ui/material_ui.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_typography.dart';

/// Geez Bid mark: an ink tile with an italic serif "G" and a vermilion
/// point — the single lowest unique bid.
class NatiBrandMark extends StatelessWidget {
  const NatiBrandMark({super.key, this.size = 44, this.useCompactIcon = false});

  final double size;

  /// Kept for API compatibility; the mark is the same at every size.
  final bool useCompactIcon;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tile = isDark ? colors.onInkDark : colors.inkDark;
    final glyph = isDark ? colors.inkDark : colors.onInkDark;

    return Semantics(
      label: 'Geez Bid',
      image: true,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tile,
          borderRadius: BorderRadius.circular(size * 0.26),
        ),
        child: Stack(
          children: [
            Align(
              alignment: const Alignment(-0.3, 0.12),
              child: Text(
                'G',
                style: NatiTypography.serif(
                  fontSize: size * 0.78,
                  color: glyph,
                  italic: true,
                  height: 1.0,
                  letterSpacing: 0,
                ),
              ),
            ),
            Positioned(
              top: size * 0.2,
              right: size * 0.2,
              child: Container(
                width: size * 0.15,
                height: size * 0.15,
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
