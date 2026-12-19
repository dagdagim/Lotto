import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../theme/nati_typography.dart';

/// The Geez Bid mark as a loading indicator.
///
/// Each beat the tile breathes, the vermilion dot (the one lowest unique
/// bid) hops and lands with a ring rippling out, and a light sheen sweeps
/// across the tile. With [intro] the mark first assembles itself: the tile
/// springs in, the "G" rises into place and the dot drops onto its corner.
/// Reduced motion shows the still mark.
class NatiLogoLoader extends StatefulWidget {
  const NatiLogoLoader({
    super.key,
    this.size = 56,
    this.intro = false,
    this.semanticLabel = 'Loading',
  });

  final double size;
  final bool intro;
  final String semanticLabel;

  @override
  State<NatiLogoLoader> createState() => _NatiLogoLoaderState();
}

class _NatiLogoLoaderState extends State<NatiLogoLoader>
    with TickerProviderStateMixin {
  static const _beat = Duration(milliseconds: 1600);
  static const _introLength = Duration(milliseconds: 950);

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: _beat,
  );
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _introLength,
    value: widget.intro ? 0 : 1,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (NatiMotion.isReducedMotion(context)) {
      _intro.value = 1;
      return;
    }
    if (widget.intro) {
      _intro.forward().whenComplete(() {
        if (mounted) _loop.repeat();
      });
    } else {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileColor = isDark ? colors.onInkDark : colors.inkDark;
    final glyphColor = isDark ? colors.inkDark : colors.onInkDark;
    final s = widget.size;
    // Room around the tile for the ripple to spread into.
    final canvas = s * 1.5;

    return Semantics(
      label: widget.semanticLabel,
      liveRegion: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: canvas,
        child: AnimatedBuilder(
          animation: Listenable.merge([_loop, _intro]),
          builder: (context, _) {
            final i = _intro.value;
            final t = _loop.value;
            final looping = _loop.isAnimating;

            // Intro phases.
            final tileIn = Curves.easeOutBack.transform(_span(i, 0, 0.55));
            final glyphIn = Curves.easeOutCubic.transform(_span(i, 0.25, 0.7));
            final dotIn = Curves.bounceOut.transform(_span(i, 0.5, 1));

            // Beat: breathe, hop, ripple, sheen.
            final breathe = looping
                ? 1 + 0.035 * math.pow(math.sin(math.pi * t), 2)
                : 1.0;
            final hopT = _span(t, 0, 0.32);
            final hop = looping ? 4 * hopT * (1 - hopT) : 0.0;
            final squash = looping
                ? math.sin(math.pi * _span(t, 0.32, 0.44))
                : 0.0;
            final rippleT = looping ? _span(t, 0.3, 1) : 0.0;
            final sheen = looping ? _span(t, 0.08, 0.62) : -1.0;

            final dotSize = s * 0.15;
            final dotDy = -s * 0.5 * (1 - dotIn) - s * 0.09 * hop;
            // Dot centre in canvas coordinates (matches NatiBrandMark).
            final inset = (canvas - s) / 2;
            final dotCentre = Offset(
              inset + s - s * 0.2 - dotSize / 2,
              inset + s * 0.2 + dotSize / 2,
            );

            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (rippleT > 0)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _RipplePainter(
                        centre: dotCentre,
                        progress: Curves.easeOutCubic.transform(rippleT),
                        startRadius: dotSize / 2,
                        endRadius: s * 0.62,
                        color: colors.accent,
                      ),
                    ),
                  ),
                Center(
                  child: Opacity(
                    opacity: _span(i, 0, 0.3),
                    child: Transform.scale(
                      scale: (0.55 + 0.45 * tileIn) * breathe,
                      child: _Tile(
                        size: s,
                        tileColor: tileColor,
                        glyphColor: glyphColor,
                        glyphProgress: glyphIn,
                        sheen: sheen,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: dotCentre.dx - dotSize / 2,
                  top: dotCentre.dy - dotSize / 2,
                  child: Opacity(
                    opacity: _span(i, 0.5, 0.6),
                    child: Transform.translate(
                      offset: Offset(0, dotDy),
                      child: Transform.scale(
                        // A little squash as it lands.
                        scaleX: 1 + 0.2 * squash,
                        scaleY: 1 - 0.2 * squash,
                        child: Container(
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Where `value` sits between `start` and `end`, clamped to 0..1.
  static double _span(double value, double start, double end) =>
      ((value - start) / (end - start)).clamp(0.0, 1.0);
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.size,
    required this.tileColor,
    required this.glyphColor,
    required this.glyphProgress,
    required this.sheen,
  });

  final double size;
  final Color tileColor;
  final Color glyphColor;
  final double glyphProgress;

  /// Sheen position across the tile, 0..1; negative hides it.
  final double sheen;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);
    final p = -0.3 + 1.6 * sheen;
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        color: tileColor,
        foregroundDecoration: sheen < 0
            ? null
            : BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: 0),
                    Colors.white.withValues(alpha: 0.16),
                    Colors.white.withValues(alpha: 0),
                  ],
                  stops: [
                    (p - 0.14).clamp(0.0, 1.0),
                    p.clamp(0.0, 1.0),
                    (p + 0.14).clamp(0.0, 1.0),
                  ],
                ),
              ),
        child: Align(
          alignment: const Alignment(-0.3, 0.12),
          child: Opacity(
            opacity: glyphProgress,
            child: Transform.translate(
              offset: Offset(0, size * 0.18 * (1 - glyphProgress)),
              child: Text(
                'G',
                style: NatiTypography.serif(
                  fontSize: size * 0.78,
                  color: glyphColor,
                  italic: true,
                  height: 1.0,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({
    required this.centre,
    required this.progress,
    required this.startRadius,
    required this.endRadius,
    required this.color,
  });

  final Offset centre;
  final double progress;
  final double startRadius;
  final double endRadius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = startRadius + (endRadius - startRadius) * progress;
    final fade = 1 - progress;
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, startRadius * 0.7 * fade)
        ..color = color.withValues(alpha: 0.55 * fade),
    );
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.progress != progress || old.centre != centre || old.color != color;
}

/// Full-area loading state: the animated mark with an optional message.
class NatiPageLoader extends StatelessWidget {
  const NatiPageLoader({super.key, this.message, this.size = 56});

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(NatiSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NatiLogoLoader(size: size, semanticLabel: message ?? 'Loading'),
            if (message != null) ...[
              const SizedBox(height: NatiSpacing.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: context.natiColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
