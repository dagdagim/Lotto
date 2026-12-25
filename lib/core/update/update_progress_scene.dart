import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../theme/nati_typography.dart';

/// Christmas season, covering both 25 December and Ethiopian Christmas
/// (Genna, 7 January).
bool isFestiveSeason(DateTime now) =>
    (now.month == 12 && now.day >= 20) || (now.month == 1 && now.day <= 8);

/// The download picture for an in-app update: a little character pulls a
/// rope over a pulley and hauls a gift box up a glass jar while the water
/// rises with the download. The jar is full exactly when the download is
/// finished. In the Christmas season it snows and the puller wears a hat.
class UpdateProgressScene extends StatefulWidget {
  const UpdateProgressScene({
    super.key,
    required this.progress,
    this.festive,
    this.semanticsLabel,
  });

  /// 0 to 1, or null while the size is not known yet.
  final double? progress;

  /// Christmas look; by default it follows the date.
  final bool? festive;

  final String? semanticsLabel;

  @override
  State<UpdateProgressScene> createState() => _UpdateProgressSceneState();
}

class _UpdateProgressSceneState extends State<UpdateProgressScene>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _clock = _SceneClock();
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _clock.target = widget.progress;
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didUpdateWidget(UpdateProgressScene old) {
    super.didUpdateWidget(old);
    _clock.target = widget.progress;
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _clock.advance(dt, still: still);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final festive = widget.festive ?? isFestiveSeason(DateTime.now());
    final percent = widget.progress == null
        ? null
        : (widget.progress!.clamp(0.0, 1.0) * 100).floor();
    return Semantics(
      label:
          widget.semanticsLabel ??
          (percent == null ? 'Downloading update' : 'Downloaded $percent%'),
      image: true,
      child: AspectRatio(
        aspectRatio: _SceneGeometry.width / _SceneGeometry.height,
        child: ClipRRect(
          borderRadius: NatiRadii.borderLg,
          child: CustomPaint(
            painter: _ScenePainter(
              clock: _clock,
              festive: festive,
              sky: [colors.inkDark, colors.inkDarkEnd],
              brand: (
                tile: colors.onInkDark,
                glyph: colors.inkDark,
                dot: colors.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Time, the shown fill level (eased towards the real one) and the moment
/// the jar became full.
class _SceneClock extends ChangeNotifier {
  double t = 0;
  double? target;
  double shown = 0;
  double? fullSince;

  bool get unknown => target == null;

  void advance(double dt, {required bool still}) {
    if (!still) t += dt;
    final goal = target ?? 0.08 + 0.04 * math.sin(t * 1.3);
    // Ease towards the real value so jumps in the download look smooth.
    shown = still ? goal : shown + (goal - shown) * (1 - math.exp(-dt * 5));
    if ((target ?? 0) >= 1 && shown > 0.995) {
      shown = 1;
      fullSince ??= t;
    } else if ((target ?? 0) < 1) {
      fullSince = null;
    }
    notifyListeners();
  }
}

abstract final class _SceneGeometry {
  static const width = 320.0;
  static const height = 230.0;
  static const ground = 204.0;

  // The glass jar.
  static const jarLeft = 172.0;
  static const jarRight = 278.0;
  static const rimTop = 50.0;
  static const innerTop = 62.0;
  static const innerBottom = 198.0;
  static const jarCenter = (jarLeft + jarRight) / 2;

  // The rope comes over the top of the pulley from the puller on the left
  // and hangs down its right side, straight down the jar's middle.
  static const pulleyRadius = 8.0;
  static const pulley = Offset(jarCenter - pulleyRadius, 22);
  static const postX = 302.0;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.clock,
    required this.festive,
    required this.sky,
    required this.brand,
  }) : super(repaint: clock);

  final _SceneClock clock;
  final bool festive;
  final List<Color> sky;

  /// The Geez Bid mark as it appears on dark backgrounds.
  final ({Color tile, Color glyph, Color dot}) brand;

  static const _waterTop = Color(0xFF5CC0FF);
  static const _waterDeep = Color(0xFF1C64D6);
  static const _gold = Color(0xFFF2C14E);
  static const _giftRed = Color(0xFFD7263D);
  static const _rope = Color(0xFFC49763);
  static const _ropeDark = Color(0xFF8A6235);
  static const _skin = Color(0xFFF5B940);
  static const _skinShade = Color(0xFFDD8A1E);
  static const _limb = Color(0xFFC9741A);
  static const _ink = Color(0xFF241A0E);
  static const _snow = Color(0xFFF4F8FF);

  // Santa.
  static const _suit = Color(0xFFD62828);
  static const _suitShade = Color(0xFF8E1414);
  static const _fur = Color(0xFFF8F6F2);
  static const _furShade = Color(0xFFD9D4CC);
  static const _face = Color(0xFFF6CBA9);
  static const _faceShade = Color(0xFFE3A07C);
  static const _bootLeather = Color(0xFF1E1A18);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _SceneGeometry.width;
    canvas.save();
    canvas.scale(scale);

    final t = clock.t;
    final p = clock.shown.clamp(0.0, 1.0);
    final done = clock.fullSince != null;
    final sinceDone = done ? t - clock.fullSince! : 0.0;

    _paintSky(canvas, t);
    if (festive) _paintSnow(canvas, t, back: true);

    final water = _waterSurface(p, t);
    _paintGantry(canvas);
    _paintGround(canvas);
    _paintJarBack(canvas);
    _paintWater(canvas, p, t, water);
    final gift = _paintGift(
      canvas,
      water,
      t,
      sinceDone: done ? sinceDone : null,
    );
    _paintJarFront(canvas);

    final puller = _Puller(
      p: p,
      t: t,
      done: done,
      sinceDone: sinceDone,
      santa: festive,
    );
    final ropeShift = done ? 0.0 : t * 26;
    _paintRope(canvas, puller, gift.tie, ropeShift, p);
    _paintGiftLid(canvas, gift, sinceDone: done ? sinceDone : null);
    _paintPulley(canvas, ropeShift);
    _paintPuller(canvas, puller);
    if (done) _paintReveal(canvas, gift.tie, sinceDone, t);
    _paintCallout(canvas, puller, p, done);
    if (festive) _paintSnow(canvas, t, back: false);

    canvas.restore();
  }

  // ---------------------------------------------------------------- sky ---

  void _paintSky(Canvas canvas, double t) {
    final rect =
        const Offset(0, 0) &
        const Size(_SceneGeometry.width, _SceneGeometry.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          festive ? [const Color(0xFF0F1B33), const Color(0xFF26406B)] : sky,
        ),
    );
    if (!festive) return;

    // Twinkling stars.
    final rnd = math.Random(7);
    final star = Paint();
    for (var i = 0; i < 18; i++) {
      final x = rnd.nextDouble() * _SceneGeometry.width;
      final y = rnd.nextDouble() * 96;
      final glow = 0.35 + 0.45 * (0.5 + 0.5 * math.sin(t * 2 + i * 1.7));
      star.color = Colors.white.withValues(alpha: glow);
      canvas.drawCircle(Offset(x, y), 0.6 + rnd.nextDouble() * 0.9, star);
    }

    // A crescent moon.
    const moon = Offset(156, 30);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: 12)),
      Path()..addOval(
        Rect.fromCircle(center: moon + const Offset(5, -3), radius: 10.5),
      ),
    );
    canvas.drawPath(
      crescent,
      Paint()
        ..color = const Color(0xFFFFE9A8).withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFEDB5));
  }

  void _paintSnow(Canvas canvas, double t, {required bool back}) {
    final rnd = math.Random(back ? 11 : 23);
    final count = back ? 34 : 18;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final x0 = rnd.nextDouble() * _SceneGeometry.width;
      final y0 = rnd.nextDouble() * _SceneGeometry.height;
      final speed = (back ? 10 : 18) + rnd.nextDouble() * 14;
      final radius = (back ? 0.8 : 1.4) + rnd.nextDouble() * (back ? 1.2 : 1.6);
      final sway = 4 + rnd.nextDouble() * 8;
      final phase = rnd.nextDouble() * math.pi * 2;
      final y = (y0 + t * speed) % (_SceneGeometry.height + 10) - 5;
      final x = x0 + math.sin(t * 0.9 + phase) * sway;
      paint.color = _snow.withValues(alpha: back ? 0.55 : 0.9);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  // ------------------------------------------------------------ the jar ---

  RRect get _jarOuter => RRect.fromLTRBAndCorners(
    _SceneGeometry.jarLeft,
    _SceneGeometry.rimTop + 6,
    _SceneGeometry.jarRight,
    _SceneGeometry.innerBottom + 4,
    topLeft: const Radius.circular(8),
    topRight: const Radius.circular(8),
    bottomLeft: const Radius.circular(24),
    bottomRight: const Radius.circular(24),
  );

  Path get _jarInner => Path()
    ..addRRect(
      RRect.fromLTRBAndCorners(
        _SceneGeometry.jarLeft + 4,
        _SceneGeometry.innerTop,
        _SceneGeometry.jarRight - 4,
        _SceneGeometry.innerBottom,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
        bottomLeft: const Radius.circular(20),
        bottomRight: const Radius.circular(20),
      ),
    );

  void _paintJarBack(Canvas canvas) {
    canvas.drawRRect(
      _jarOuter,
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );
  }

  /// The water line at [x] (smaller is higher).
  double Function(double x) _waterSurface(double p, double t) {
    const top = _SceneGeometry.innerTop;
    const bottom = _SceneGeometry.innerBottom;
    final level = bottom - p * (bottom - top);
    // Calm water when empty, livelier once it has some depth.
    final amp = 3.2 * math.min(1.0, p * 6);
    return (x) =>
        level +
        amp * math.sin(x / 17 + t * 2.4) +
        amp * 0.4 * math.sin(x / 7 - t * 3.1);
  }

  Path _waterPath(double Function(double) surface, {double lift = 0}) {
    const left = _SceneGeometry.jarLeft;
    const right = _SceneGeometry.jarRight;
    final path = Path()..moveTo(left, _SceneGeometry.height);
    for (var x = left; x <= right; x += 3) {
      path.lineTo(x, surface(x) + lift);
    }
    return path
      ..lineTo(right, _SceneGeometry.height)
      ..close();
  }

  void _paintWater(
    Canvas canvas,
    double p,
    double t,
    double Function(double) surface,
  ) {
    if (p <= 0.001) return;
    canvas.save();
    canvas.clipPath(_jarInner);

    // A paler wave behind, slightly out of step, gives the water depth.
    final backSurface = _waterSurface(p, t + 0.9);
    canvas.drawPath(
      _waterPath(backSurface, lift: -2),
      Paint()..color = _waterTop.withValues(alpha: 0.45),
    );
    canvas.drawPath(
      _waterPath(surface),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, surface(_SceneGeometry.jarCenter)),
          const Offset(0, _SceneGeometry.innerBottom),
          [_waterTop, _waterDeep],
        ),
    );

    // Bubbles rise from the bottom and fade just under the surface.
    final rnd = math.Random(3);
    final bubble = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final depth =
        _SceneGeometry.innerBottom - surface(_SceneGeometry.jarCenter);
    for (var i = 0; i < 14; i++) {
      final x0 = _SceneGeometry.jarLeft + 12 + rnd.nextDouble() * 82;
      final speed = 0.18 + rnd.nextDouble() * 0.3;
      final offset = rnd.nextDouble();
      final r = 1.4 + rnd.nextDouble() * 2.6;
      final k = (offset + t * speed) % 1;
      final y = _SceneGeometry.innerBottom - 4 - k * depth;
      final x = x0 + math.sin(t * 2 + i) * 2.5;
      final fade = (1 - k) * math.min(1.0, depth / 30);
      if (fade <= 0) continue;
      bubble.color = Colors.white.withValues(alpha: 0.65 * fade);
      canvas.drawCircle(Offset(x, y), r, bubble);
      canvas.drawCircle(
        Offset(x - r * 0.35, y - r * 0.35),
        r * 0.25,
        Paint()..color = Colors.white.withValues(alpha: 0.7 * fade),
      );
    }

    // A thin bright line on the crest.
    final crest = Path();
    for (var x = _SceneGeometry.jarLeft; x <= _SceneGeometry.jarRight; x += 3) {
      x == _SceneGeometry.jarLeft
          ? crest.moveTo(x, surface(x))
          : crest.lineTo(x, surface(x));
    }
    canvas.drawPath(
      crest,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.restore();
  }

  void _paintJarFront(Canvas canvas) {
    // Glass: outline, rim and a long highlight.
    final glass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = Colors.white.withValues(alpha: 0.42);
    canvas.drawRRect(_jarOuter, glass);
    final rim = RRect.fromLTRBR(
      _SceneGeometry.jarLeft - 6,
      _SceneGeometry.rimTop,
      _SceneGeometry.jarRight + 6,
      _SceneGeometry.rimTop + 9,
      const Radius.circular(5),
    );
    canvas.drawRRect(
      rim,
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.drawRRect(rim, glass);
    canvas.drawLine(
      const Offset(_SceneGeometry.jarLeft + 11, 76),
      const Offset(_SceneGeometry.jarLeft + 11, 168),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.drawLine(
      const Offset(_SceneGeometry.jarLeft + 18, 80),
      const Offset(_SceneGeometry.jarLeft + 18, 104),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    if (festive) {
      _snowCap(canvas, rim.outerRect.topLeft + const Offset(2, 1), 48);
      _snowCap(canvas, rim.outerRect.topRight + const Offset(-34, 1), 32);
    }
  }

  void _snowCap(Canvas canvas, Offset start, double width) {
    final path = Path()..moveTo(start.dx, start.dy + 1);
    final bumps = (width / 9).round();
    for (var i = 0; i < bumps; i++) {
      final x = start.dx + width * (i + 0.5) / bumps;
      path.quadraticBezierTo(
        x,
        start.dy - 4.5 - (i.isEven ? 1 : 0),
        start.dx + width * (i + 1) / bumps,
        start.dy + 1,
      );
    }
    path.close();
    canvas.drawPath(path, Paint()..color = _snow);
  }

  // --------------------------------------------------- gift and pulley ---

  /// Draws the gift's box floating on the water. Its lid is drawn later, over
  /// the rope's knot, so that it can pop off when the download is done.
  _Gift _paintGift(
    Canvas canvas,
    double Function(double) surface,
    double t, {
    double? sinceDone,
  }) {
    const x = _SceneGeometry.jarCenter;
    final bottom = math.min(surface(x) + 6, _SceneGeometry.innerBottom - 1);
    // Bobbing on the water; an excited wobble just before it opens.
    var tilt = 0.06 * math.sin(t * 2.4);
    if (sinceDone != null && sinceDone < 0.45) {
      tilt += 0.14 * math.sin(sinceDone * 42) * (1 - sinceDone / 0.45);
    }
    canvas.save();
    canvas.translate(x, bottom);
    canvas.rotate(tilt);
    const box = Rect.fromLTRB(-13, -20, 13, 0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(3)),
      Paint()
        ..shader = ui.Gradient.linear(box.topLeft, box.bottomRight, [
          _giftRed,
          const Color(0xFFA5162B),
        ]),
    );
    final ribbon = Paint()..color = _gold;
    canvas.drawRect(const Rect.fromLTRB(-2.5, -20, 2.5, 0), ribbon);
    canvas.drawRect(const Rect.fromLTRB(-13, -12, 13, -8), ribbon);
    if (sinceDone != null && sinceDone > 0.4) {
      // Open: a glimpse of the warm inside.
      canvas.drawRect(
        const Rect.fromLTRB(-11, -21, 11, -18),
        Paint()..color = const Color(0xFF6E0F1E),
      );
    }
    canvas.restore();
    return _Gift(base: Offset(x, bottom), tilt: tilt);
  }

  void _paintGiftLid(Canvas canvas, _Gift gift, {double? sinceDone}) {
    // 0 closed, 1 gone: the lid springs up and spins away.
    final k = sinceDone == null
        ? 0.0
        : ((sinceDone - 0.4) / 0.7).clamp(0.0, 1.0);
    if (k >= 1) return;
    final ease = Curves.easeOutCubic.transform(k);
    canvas.save();
    canvas.translate(gift.base.dx, gift.base.dy);
    canvas.rotate(gift.tilt);
    canvas.translate(ease * 30, -ease * 42 + k * k * 18);
    canvas.rotate(ease * 1.3);
    final fade = 1 - k * k;
    final ribbon = Paint()..color = _gold.withValues(alpha: fade);
    canvas.drawRRect(
      RRect.fromLTRBR(-15, -24, 15, -19, const Radius.circular(2)),
      Paint()..color = const Color(0xFFE23A50).withValues(alpha: fade),
    );
    canvas.drawRect(const Rect.fromLTRB(-2.5, -24, 2.5, -19), ribbon);
    final bow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = _gold.withValues(alpha: fade);
    canvas.drawOval(const Rect.fromLTRB(-10, -31, -1, -24), bow);
    canvas.drawOval(const Rect.fromLTRB(1, -31, 10, -24), bow);
    canvas.restore();
  }

  /// Out of the open gift: a burst of light and the Geez Bid mark, which
  /// springs up and settles in front of the full jar.
  void _paintReveal(Canvas canvas, Offset from, double since, double t) {
    final glowK = ((since - 0.45) / 0.5).clamp(0.0, 1.0);
    final riseK = ((since - 0.6) / 0.9).clamp(0.0, 1.0);
    if (glowK <= 0) return;

    const rest = Offset(_SceneGeometry.jarCenter, 128);
    final rise = Curves.easeOutBack.transform(riseK);
    final bob = riseK >= 1 ? math.sin(t * 2.2) * 2 : 0.0;
    final center =
        Offset.lerp(from, rest, Curves.easeInOutCubic.transform(riseK))! +
        Offset(0, -math.sin(riseK * math.pi) * 22 + bob);
    final size = 10 + 44 * rise;

    // A burst of light where the lid was, then a calm halo behind the mark.
    final burst = Curves.easeOut.transform(glowK);
    canvas.drawCircle(
      from,
      10 + burst * 46,
      Paint()
        ..color = _gold.withValues(alpha: 0.55 * (1 - burst))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    final halo = 0.45 + 0.12 * math.sin(t * 2.4);
    canvas.drawCircle(
      center,
      size * 0.95,
      Paint()
        ..color = const Color(0xFFFFE7A3).withValues(alpha: halo * riseK)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    // Rays turning slowly behind it.
    if (riseK > 0.6) {
      final rays = Paint()
        ..color = Colors.white.withValues(alpha: 0.10 * (riseK - 0.6) / 0.4);
      for (var i = 0; i < 10; i++) {
        final a = t * 0.35 + i * math.pi / 5;
        final path = Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx + math.cos(a - 0.09) * size * 1.4,
            center.dy + math.sin(a - 0.09) * size * 1.4,
          )
          ..lineTo(
            center.dx + math.cos(a + 0.09) * size * 1.4,
            center.dy + math.sin(a + 0.09) * size * 1.4,
          )
          ..close();
        canvas.drawPath(path, rays);
      }
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((1 - rise) * -0.5);
    _paintBrandMark(canvas, size, opacity: (riseK * 4).clamp(0.0, 1.0));
    canvas.restore();

    if (riseK >= 1) {
      _paintSparkles(canvas, center, since - 1.5, spread: size * 0.55);
    }
  }

  /// The Geez Bid mark centred on the origin: a rounded tile, an italic
  /// serif "G" and the vermilion dot (as NatiBrandMark draws it).
  void _paintBrandMark(Canvas canvas, double size, {double opacity = 1}) {
    final tile = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: size, height: size),
      Radius.circular(size * 0.26),
    );
    if (opacity >= 1) {
      canvas.drawShadow(Path()..addRRect(tile), Colors.black, 6, false);
    }
    canvas.drawRRect(
      tile,
      Paint()..color = brand.tile.withValues(alpha: opacity),
    );
    final g = TextPainter(
      text: TextSpan(
        text: 'G',
        style: TextStyle(
          fontFamily: NatiTypography.serifFamily,
          fontStyle: FontStyle.italic,
          fontSize: size * 0.78,
          height: 1,
          color: brand.glyph.withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Alignment(-0.3, 0.12) inside the tile, like the widget.
    final left = -size / 2 + (size - g.width) / 2 * (1 - 0.3);
    final top = -size / 2 + (size - g.height) / 2 * (1 + 0.12);
    g.paint(canvas, Offset(left, top));
    final dot = size * 0.15;
    canvas.drawCircle(
      Offset(size / 2 - size * 0.2 - dot / 2, -size / 2 + size * 0.2 + dot / 2),
      dot / 2,
      Paint()..color = brand.dot.withValues(alpha: opacity),
    );
  }

  void _paintGantry(Canvas canvas) {
    final beam = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const post = _SceneGeometry.postX;
    canvas.drawLine(
      const Offset(post, _SceneGeometry.ground),
      const Offset(post, 16),
      beam,
    );
    canvas.drawLine(
      Offset(_SceneGeometry.pulley.dx, 18),
      const Offset(post + 2, 18),
      beam,
    );
    // A brace for strength.
    canvas.drawLine(
      const Offset(post - 22, 18),
      const Offset(post, 40),
      beam..strokeWidth = 2.5,
    );
    if (festive) {
      _snowCap(
        canvas,
        Offset(_SceneGeometry.pulley.dx + 12, 16),
        post - _SceneGeometry.pulley.dx - 8,
      );
    }
  }

  void _paintPulley(Canvas canvas, double ropeShift) {
    const c = _SceneGeometry.pulley;
    const r = _SceneGeometry.pulleyRadius;
    canvas.drawCircle(c, r + 1.5, Paint()..color = const Color(0xFF3B4A66));
    canvas.drawCircle(
      c,
      r + 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.6),
    );
    final spoke = Paint()
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.55);
    final turn = -ropeShift / r;
    for (var i = 0; i < 3; i++) {
      final a = turn + i * math.pi / 3;
      final d = Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawLine(c - d, c + d, spoke);
    }
    canvas.drawCircle(c, 2.2, Paint()..color = _gold);
  }

  // ------------------------------------------------------------- rope ---

  void _paintRope(
    Canvas canvas,
    _Puller puller,
    Offset tie,
    double shift,
    double p,
  ) {
    const c = _SceneGeometry.pulley;
    const r = _SceneGeometry.pulleyRadius;
    final hand = puller.frontHand;

    // Where the rope from the hands first touches the wheel (upper side).
    final toHand = hand - c;
    final d = toHand.distance;
    final base = math.atan2(toHand.dy, toHand.dx);
    final spread = math.acos((r / d).clamp(-1.0, 1.0));
    final a1 = base + spread;
    final a2 = base - spread;
    final touchA = c + Offset(math.cos(a1), math.sin(a1)) * r;
    final touchB = c + Offset(math.cos(a2), math.sin(a2)) * r;
    final touch = touchA.dy < touchB.dy ? touchA : touchB;
    final touchAngle = touch == touchA ? a1 : a2;
    final drop = c + const Offset(r, 0);

    final rope = Path()
      ..moveTo(hand.dx, hand.dy)
      ..lineTo(touch.dx, touch.dy)
      ..arcTo(
        Rect.fromCircle(center: c, radius: r),
        touchAngle,
        _sweepTo(touchAngle, 0),
        false,
      )
      ..lineTo(drop.dx, tie.dy);

    // The pulled length piles up in a coil behind the puller.
    final tail = puller.backHand;
    final coil = puller.coilCenter;
    final slack = Path()
      ..moveTo(tail.dx, tail.dy)
      ..quadraticBezierTo(
        tail.dx - 6,
        _SceneGeometry.ground - 6,
        coil.dx + 8,
        coil.dy,
      );

    final body = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _rope;
    canvas.drawPath(slack, body);
    final loops = 1 + (p * 3).floor();
    final ringEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.4
      ..color = _ropeDark;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = _rope;
    for (var i = 0; i < loops; i++) {
      final oval = Rect.fromCenter(
        center: coil - Offset(0, i * 3.4),
        width: 24 - i * 2.5,
        height: 7,
      );
      canvas.drawOval(oval, ringEdge);
      canvas.drawOval(oval, ring);
    }
    canvas.drawPath(rope, body);

    // Twist marks that slide along as the rope is hauled in.
    final marks = Paint()
      ..strokeWidth = 1.2
      ..color = _ropeDark;
    for (final metric in rope.computeMetrics()) {
      // Hauled towards the puller, so the marks travel back along the path.
      for (var s = (-shift) % 6; s < metric.length; s += 6) {
        final tangent = metric.getTangentForOffset(s);
        if (tangent == null) continue;
        final n = Offset(-tangent.vector.dy, tangent.vector.dx) * 1.6;
        final along = tangent.vector * 1.1;
        canvas.drawLine(
          tangent.position - n - along,
          tangent.position + n + along,
          marks,
        );
      }
    }
  }

  /// Clockwise sweep on screen (y points down) from [from] to [to], i.e.
  /// over the top of the wheel from its upper-left side to its right side.
  double _sweepTo(double from, double to) {
    var sweep = to - from;
    while (sweep <= 0) {
      sweep += math.pi * 2;
    }
    while (sweep > math.pi * 2) {
      sweep -= math.pi * 2;
    }
    return sweep;
  }

  // ------------------------------------------------------------ ground ---

  void _paintGround(Canvas canvas) {
    if (!festive) {
      canvas.drawRect(
        const Rect.fromLTRB(
          0,
          _SceneGeometry.ground,
          _SceneGeometry.width,
          _SceneGeometry.height,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.06),
      );
      return;
    }
    final bank = Path()..moveTo(0, _SceneGeometry.ground - 2);
    bank.cubicTo(
      60,
      _SceneGeometry.ground - 9,
      110,
      _SceneGeometry.ground + 2,
      170,
      _SceneGeometry.ground - 3,
    );
    bank.cubicTo(
      220,
      _SceneGeometry.ground - 8,
      270,
      _SceneGeometry.ground + 1,
      _SceneGeometry.width,
      _SceneGeometry.ground - 5,
    );
    bank
      ..lineTo(_SceneGeometry.width, _SceneGeometry.height)
      ..lineTo(0, _SceneGeometry.height)
      ..close();
    canvas.drawPath(
      bank,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, _SceneGeometry.ground - 8),
          const Offset(0, _SceneGeometry.height),
          [_snow, const Color(0xFFC9D7EE)],
        ),
    );
  }

  // ------------------------------------------------------------ puller ---

  void _paintPuller(Canvas canvas, _Puller pl) {
    if (pl.santa) {
      _paintSanta(canvas, pl);
      return;
    }
    final limb = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round
      ..color = _limb;

    // Back arm first, so the body covers its shoulder.
    _arm(canvas, pl.shoulder, pl.backHand, limb);

    // Legs braced against the pull.
    for (final foot in [pl.backFoot, pl.frontFoot]) {
      final hip = pl.world(Offset(foot == pl.frontFoot ? 5 : -5, -26));
      canvas.drawLine(hip, foot, limb);
      canvas.drawOval(
        Rect.fromCenter(
          center: foot + const Offset(3, 0),
          width: 11,
          height: 5.5,
        ),
        Paint()..color = _ink,
      );
    }

    canvas.save();
    canvas.translate(pl.feet.dx, pl.feet.dy - pl.hop);
    canvas.rotate(pl.lean);

    // Body: one round bean with a soft shade.
    const bodyRect = Rect.fromLTRB(-19, -76, 19, -24);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(19)),
      Paint()
        ..shader = ui.Gradient.radial(const Offset(-6, -60), 44, [
          _skin,
          _skinShade,
        ]),
    );
    // Belly patch.
    canvas.drawOval(
      const Rect.fromLTRB(-10, -50, 12, -28),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    // Face, looking towards the jar.
    final blink = (pl.t % 3.6) > 3.45;
    final eye = Paint()..color = _ink;
    for (final ex in [3.0, 12.0]) {
      if (blink) {
        canvas.drawLine(
          Offset(ex - 2.6, -58),
          Offset(ex + 2.6, -58),
          eye..strokeWidth = 1.6,
        );
      } else {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(ex, -58), width: 5, height: 6.4),
          eye,
        );
        canvas.drawCircle(
          Offset(ex + 1, -59.4),
          1.1,
          Paint()..color = Colors.white,
        );
      }
    }
    canvas.drawCircle(
      const Offset(15, -51),
      3.2,
      Paint()..color = const Color(0xFFFF7A7A).withValues(alpha: 0.55),
    );
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    if (pl.done) {
      canvas.drawArc(
        const Rect.fromLTRB(3, -54, 13, -46),
        0.2,
        math.pi - 0.4,
        false,
        mouth,
      );
    } else {
      // Puffing with effort.
      final puff = 1.6 + 0.6 * math.sin(pl.phase * 2);
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(9, -49),
          width: puff * 2,
          height: puff * 2.4,
        ),
        mouth,
      );
    }

    canvas.restore();

    // Front arm over the body.
    _arm(canvas, pl.shoulder, pl.frontHand, limb);
    for (final h in [pl.backHand, pl.frontHand]) {
      canvas.drawCircle(h, 3.2, Paint()..color = _skin);
    }
  }

  void _arm(Canvas canvas, Offset shoulder, Offset hand, Paint paint) {
    final mid = Offset.lerp(shoulder, hand, 0.5)! + const Offset(0, 5);
    canvas.drawPath(
      Path()
        ..moveTo(shoulder.dx, shoulder.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, hand.dx, hand.dy),
      paint,
    );
  }

  // ------------------------------------------------------------- Santa ---

  void _paintSanta(Canvas canvas, _Puller pl) {
    // Legs: red trousers into black boots, braced against the pull.
    final trousers = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = _suitShade;
    for (final front in [false, true]) {
      final foot = front ? pl.frontFoot : pl.backFoot;
      final hip = pl.world(Offset(front ? 7 : -5, -30));
      final knee = Offset.lerp(hip, foot, 0.5)! + Offset(front ? 4 : -2, 0);
      canvas.drawPath(
        Path()
          ..moveTo(hip.dx, hip.dy)
          ..quadraticBezierTo(knee.dx, knee.dy, foot.dx, foot.dy - 8),
        trousers..color = front ? _suit : _suitShade,
      );
      _boot(canvas, foot);
    }

    // Back arm behind the coat.
    _sleeve(canvas, pl.shoulder, pl.backHand, back: true);

    canvas.save();
    canvas.translate(pl.feet.dx, pl.feet.dy - pl.hop);
    canvas.rotate(pl.lean);

    // The coat: broad shoulders and a round belly.
    final coat = Path()
      ..addRRect(RRect.fromLTRBR(-17, -76, 17, -46, const Radius.circular(14)))
      ..addOval(
        Rect.fromCenter(center: const Offset(4, -45), width: 50, height: 46),
      );
    canvas.drawPath(
      coat,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(-2, -60),
          46,
          [const Color(0xFFE84A3C), _suit, _suitShade],
          const [0, 0.55, 1],
        ),
    );
    // Belt and gold buckle, following the belly.
    canvas.save();
    canvas.clipPath(coat);
    canvas.drawRect(
      const Rect.fromLTRB(-30, -44, 34, -37),
      Paint()..color = const Color(0xFF15110F),
    );
    canvas.restore();
    final buckle = RRect.fromLTRBR(
      16,
      -46,
      26,
      -35,
      const Radius.circular(1.5),
    );
    canvas.drawRRect(
      buckle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = _gold,
    );
    // Fur: down the opening of the coat and around the hem.
    canvas.save();
    canvas.clipPath(coat);
    _furBand(
      canvas,
      Path()
        ..moveTo(10, -76)
        ..quadraticBezierTo(17, -52, 14, -22),
      width: 6,
    );
    canvas.restore();
    _furBand(
      canvas,
      Path()
        ..moveTo(-16, -30)
        ..quadraticBezierTo(4, -17, 24, -30),
      width: 6.5,
    );

    // Head, beard and hat.
    _santaHead(canvas, pl);
    canvas.restore();

    // Front arm over the coat.
    _sleeve(canvas, pl.shoulder, pl.frontHand, back: false);
  }

  void _boot(Canvas canvas, Offset foot) {
    final boot = Path()
      ..moveTo(foot.dx - 6, foot.dy - 12)
      ..lineTo(foot.dx + 3, foot.dy - 12)
      ..quadraticBezierTo(foot.dx + 4, foot.dy - 5, foot.dx + 11, foot.dy - 4)
      ..quadraticBezierTo(foot.dx + 14, foot.dy - 3, foot.dx + 13, foot.dy)
      ..lineTo(foot.dx - 7, foot.dy)
      ..close();
    canvas.drawPath(boot, Paint()..color = _bootLeather);
    canvas.drawLine(
      Offset(foot.dx - 2, foot.dy - 9),
      Offset(foot.dx + 1, foot.dy - 9),
      Paint()
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.25),
    );
    // Fur cuff at the top of the boot.
    canvas.drawRRect(
      RRect.fromLTRBR(
        foot.dx - 8,
        foot.dy - 15,
        foot.dx + 5,
        foot.dy - 10,
        const Radius.circular(2.5),
      ),
      Paint()..color = _fur,
    );
  }

  void _sleeve(
    Canvas canvas,
    Offset shoulder,
    Offset hand, {
    required bool back,
  }) {
    final elbow = Offset.lerp(shoulder, hand, 0.5)! + const Offset(-1, 6);
    final cuff = Offset.lerp(elbow, hand, 0.72)!;
    canvas.drawPath(
      Path()
        ..moveTo(shoulder.dx, shoulder.dy)
        ..quadraticBezierTo(elbow.dx, elbow.dy, cuff.dx, cuff.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = back ? _suitShade : _suit,
    );
    canvas.drawCircle(cuff, 5, Paint()..color = back ? _furShade : _fur);
    // White glove gripping the rope.
    canvas.drawCircle(hand, 4.4, Paint()..color = back ? _furShade : _fur);
    canvas.drawCircle(
      hand,
      4.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.black.withValues(alpha: 0.18),
    );
  }

  void _furBand(Canvas canvas, Path path, {required double width}) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = _fur,
    );
    // A soft shade along one edge reads as fluff.
    canvas.drawPath(
      path.shift(const Offset(0, 1.6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.35
        ..strokeCap = StrokeCap.round
        ..color = _furShade.withValues(alpha: 0.7),
    );
  }

  void _santaHead(Canvas canvas, _Puller pl) {
    const face = Offset(11, -86);
    // Face and ear.
    canvas.drawCircle(
      face,
      11.5,
      Paint()
        ..shader = ui.Gradient.radial(face + const Offset(3, -3), 14, [
          _face,
          _faceShade,
        ]),
    );
    canvas.drawCircle(
      face + const Offset(-8, 1),
      3.2,
      Paint()..color = _faceShade,
    );

    // The beard: soft white clouds from ear to chest.
    final beard = Path();
    for (final (c, r) in [
      (const Offset(1, -80), 6.0),
      (const Offset(3, -72), 7.5),
      (const Offset(10, -75), 9.5),
      (const Offset(20, -77), 7.5),
      (const Offset(19, -69), 7.5),
      (const Offset(6, -64), 7.5),
      (const Offset(14, -62), 8.0),
      (const Offset(9, -55), 6.0),
      (const Offset(15, -53), 4.5),
    ]) {
      beard.addOval(Rect.fromCircle(center: c, radius: r));
    }
    canvas.drawPath(
      beard,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, -84),
          const Offset(0, -48),
          [_fur, _furShade],
        ),
    );
    // Curls in the beard.
    final curl = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..color = _furShade;
    for (final (c, a) in [
      (const Offset(5, -68), 0.4),
      (const Offset(13, -66), 0.0),
      (const Offset(10, -58), 0.3),
      (const Offset(18, -72), -0.2),
    ]) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 3),
        math.pi * 0.15 + a,
        math.pi * 0.7,
        false,
        curl,
      );
    }

    // Cheek, nose, moustache, brow and eye.
    canvas.drawCircle(
      face + const Offset(5, 3),
      3.4,
      Paint()..color = const Color(0xFFF08A8A).withValues(alpha: 0.6),
    );
    canvas.drawOval(
      Rect.fromCenter(center: face + const Offset(4, 7), width: 10, height: 5),
      Paint()..color = _fur,
    );
    canvas.drawOval(
      Rect.fromCenter(center: face + const Offset(13, 6), width: 11, height: 5),
      Paint()..color = _fur,
    );
    canvas.drawCircle(
      face + const Offset(11, 2),
      3.1,
      Paint()..color = _faceShade,
    );
    canvas.drawCircle(
      face + const Offset(10.2, 1.2),
      1,
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: face + const Offset(6, -5.8),
        width: 9.5,
        height: 3.8,
      ),
      Paint()..color = _fur,
    );
    final eye = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A1C14);
    if (pl.done) {
      // Bright, happy eye.
      canvas.drawCircle(
        face + const Offset(6, -2),
        1.8,
        eye..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        face + const Offset(6.6, -2.6),
        0.6,
        Paint()..color = Colors.white,
      );
    } else {
      // Squinting with the effort of the pull.
      canvas.drawArc(
        Rect.fromCenter(
          center: face + const Offset(6, -2),
          width: 5,
          height: 3.4,
        ),
        math.pi * 1.05,
        math.pi * 0.9,
        false,
        eye,
      );
    }

    // The hat flops back and swings with each pull.
    final sway =
        2.5 * math.sin(pl.t * 2.2) + (pl.done ? 0 : 1.5 * math.sin(pl.phase));
    final tip = Offset(-17 + sway, -101);
    final hat = Path()
      ..moveTo(-1, -95)
      ..cubicTo(1, -110, 15, -117, 24, -96)
      ..close()
      ..moveTo(3, -106)
      ..quadraticBezierTo(-6, -114, tip.dx, tip.dy)
      ..quadraticBezierTo(-4, -104, 10, -101)
      ..close();
    canvas.drawPath(
      hat,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-16, -112),
          const Offset(20, -94),
          [_suitShade, _suit, const Color(0xFFE84A3C)],
          const [0, 0.55, 1],
        ),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(-3, -99, 26, -91, const Radius.circular(4)),
      Paint()..color = _fur,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(-3, -95, 26, -91, const Radius.circular(3)),
      Paint()..color = _furShade.withValues(alpha: 0.5),
    );
    canvas.drawCircle(tip, 4.6, Paint()..color = _fur);
    canvas.drawCircle(
      tip + const Offset(1, 1.4),
      2.4,
      Paint()..color = _furShade.withValues(alpha: 0.6),
    );
  }

  /// The puller calls out the progress from a speech bubble.
  void _paintCallout(Canvas canvas, _Puller pl, double p, bool done) {
    final label = done
        ? 'Done!'
        : clock.unknown
        ? '…'
        : '${(p * 100).floor()}%';
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: done ? const Color(0xFF15803D) : _ink,
          fontSize: 21,
          fontFamily: NatiTypography.sansFamily,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final float = math.sin(pl.t * 2) * 1.2;
    final center = Offset(pl.feet.dx + 6, 50 + float);
    final w = math.max(64.0, text.width + 26);
    const h = 36.0;
    final bubble = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      const Radius.circular(18),
    );
    final tail = Path()
      ..moveTo(center.dx - 12, center.dy + h / 2 - 2)
      ..quadraticBezierTo(
        center.dx - 16,
        center.dy + h / 2 + 8,
        center.dx - 24,
        center.dy + h / 2 + 12,
      )
      ..quadraticBezierTo(
        center.dx - 6,
        center.dy + h / 2 + 8,
        center.dx + 2,
        center.dy + h / 2 - 2,
      )
      ..close();
    final shape = Path()
      ..addRRect(bubble)
      ..addPath(tail, Offset.zero);
    canvas.drawShadow(shape, Colors.black, 4, false);
    final fill = Paint()..color = Colors.white;
    canvas.drawRRect(bubble, fill);
    canvas.drawPath(tail, fill);
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  }

  void _paintSparkles(
    Canvas canvas,
    Offset at,
    double since, {
    double spread = 10,
  }) {
    if (since < 0) return;
    final paint = Paint()..color = _gold;
    for (var i = 0; i < 7; i++) {
      final cycle = (since * 0.8 + i / 7) % 1;
      final a = i * math.pi * 2 / 7 + 0.3;
      final pos =
          at + Offset(math.cos(a), math.sin(a) * 0.8) * (spread + cycle * 26);
      final s = 3.6 * (1 - cycle);
      paint.color = (i.isEven ? _gold : Colors.white).withValues(
        alpha: 1 - cycle,
      );
      final star = Path()
        ..moveTo(pos.dx, pos.dy - s * 1.6)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + s * 1.6, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + s * 1.6)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - s * 1.6, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - s * 1.6)
        ..close();
      canvas.drawPath(star, paint);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.festive != festive ||
      old.clock != clock ||
      old.sky != sky ||
      old.brand != brand;
}

/// Where the little puller's body, hands and feet are at time [t].
class _Puller {
  _Puller({
    required double p,
    required this.t,
    required this.done,
    required double sinceDone,
    this.santa = false,
  }) : phase = t * math.pi * 2 / 0.95,
       feet = Offset(88 - p * 30, _SceneGeometry.ground - 1),
       lean = done ? -0.08 : -0.3,
       hop = done && sinceDone < 1.6
           ? 12 *
                 math.sin(sinceDone * math.pi * 2.5).abs() *
                 (1 - sinceDone / 1.6)
           : 0;

  final double t;
  final bool done;
  final bool santa;
  final double phase;
  final Offset feet;
  final double lean;
  final double hop;

  /// A point given relative to the feet (before leaning) in scene space.
  Offset world(Offset local) {
    final c = math.cos(lean);
    final s = math.sin(lean);
    return feet +
        Offset(local.dx * c - local.dy * s, local.dx * s + local.dy * c) -
        Offset(0, hop);
  }

  Offset get shoulder =>
      world(santa ? const Offset(4, -68) : const Offset(4, -48));

  Offset get _grip =>
      world(santa ? const Offset(34, -58) : const Offset(28, -50));

  /// Hand over hand: the front hand reaches up the rope and pulls back.
  Offset get frontHand {
    final reach = done ? 0.0 : 3.5 * math.sin(phase);
    return _grip + _ropeDirection * reach;
  }

  Offset get backHand {
    final reach = done ? 0.0 : 3.5 * math.sin(phase + math.pi);
    return _grip - _ropeDirection * (9 - reach);
  }

  Offset get _ropeDirection {
    final d = _SceneGeometry.pulley - _grip;
    return d / d.distance;
  }

  Offset get frontFoot =>
      feet +
      Offset(12 + (done ? 0 : 1.5 * math.sin(phase)), 0) -
      Offset(0, hop);
  Offset get backFoot =>
      feet +
      Offset(-9 + (done ? 0 : 1.5 * math.sin(phase + math.pi)), 0) -
      Offset(0, hop);

  Offset get coilCenter => Offset(feet.dx - 30, _SceneGeometry.ground - 3);
}

/// Where the gift floats and how it leans; the rope ties to its box.
class _Gift {
  const _Gift({required this.base, required this.tilt});

  final Offset base;
  final double tilt;

  Offset get tie => base + Offset(math.sin(tilt) * 20, -20);
}
