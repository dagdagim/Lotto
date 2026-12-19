import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/theme/nati_typography.dart';
import '../../../../core/widgets/nati_brand_mark.dart';
import '../../../../core/widgets/nati_button.dart';
import '../providers/auth_controller.dart';

/// Three slides that teach the game with the game's own objects: a ticket,
/// a sealed bid, and the board at close. Each slide is a small scene drawn in
/// widgets, so it stays crisp, themes with dark mode, and needs no artwork.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide({
    required this.lead,
    required this.accent,
    required this.body,
    required this.sceneLabel,
    required this.scene,
  });

  /// Headline in two parts; [accent] is set in italic vermilion.
  final String lead;
  final String accent;
  final String body;
  final String sceneLabel;
  final Widget scene;
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  static const List<_Slide> _slides = [
    _Slide(
      lead: 'One ticket,',
      accent: 'one bid.',
      body:
          'Choose a prize and buy a ticket at the price shown on it. '
          'Every ticket carries exactly one sealed bid.',
      sceneLabel: 'An entry ticket for 50 ETB in front of the prize it is for.',
      scene: _TicketScene(),
    ),
    _Slide(
      lead: 'Your bid stays',
      accent: 'sealed.',
      body:
          'Pick any amount from 0.01 to 99.99 ETB. Nobody sees what others '
          'chose. Once your payment clears, you see if yours is unique.',
      sceneLabel:
          'A sealed bid of 12.34 ETB on a scale from 0.01 to 99.99, marked currently unique.',
      scene: _SealedBidScene(),
    ),
    _Slide(
      lead: 'Lowest unique',
      accent: 'wins.',
      body:
          'At close, the lowest amount chosen by exactly one person takes '
          'the prize. Every result is audited before it is published.',
      sceneLabel:
          'The board at close: amounts chosen by several people are struck out; '
          '0.08 ETB, chosen once, wins.',
      scene: _BoardScene(),
    ),
  ];

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goTo(int index) async {
    final duration = NatiMotion.effectiveDuration(context, NatiMotion.slow);
    if (duration == Duration.zero) {
      _pageController.jumpToPage(index);
      return;
    }
    await _pageController.animateToPage(
      index,
      duration: duration,
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _finish({required bool signIn}) async {
    await ref.read(authControllerProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(signIn ? '/auth?mode=signin' : '/auth?mode=register');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = NatiMotion.isReducedMotion(context);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pad = NatiSpacing.pageHorizontalPadding(constraints.maxWidth);
            final compact = constraints.maxHeight < 700;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad, 8, pad - 8, 0),
                      child: Row(
                        children: [
                          const NatiBrandMark(size: 30),
                          const SizedBox(width: 10),
                          Text(
                            'Geez Bid',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _finish(signIn: true),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: colors.textSecondary,
                            ),
                            child: const Text('Sign in'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _slides.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => _SlidePage(
                          slide: _slides[i],
                          index: i,
                          count: _slides.length,
                          controller: _pageController,
                          horizontalPadding: pad,
                          compact: compact,
                          parallax: !reduceMotion,
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        pad,
                        NatiSpacing.sm,
                        pad,
                        compact ? NatiSpacing.sm : NatiSpacing.md,
                      ),
                      child: Column(
                        children: [
                          _Progress(
                            count: _slides.length,
                            index: _index,
                            onSelect: _goTo,
                          ),
                          SizedBox(
                            height: compact ? NatiSpacing.sm : NatiSpacing.md,
                          ),
                          NatiButton(
                            label: _isLast ? 'Get Started' : 'Next',
                            onPressed: _isLast
                                ? () => _finish(signIn: false)
                                : () => _goTo(_index + 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SlidePage extends StatelessWidget {
  const _SlidePage({
    required this.slide,
    required this.index,
    required this.count,
    required this.controller,
    required this.horizontalPadding,
    required this.compact,
    required this.parallax,
  });

  final _Slide slide;
  final int index;
  final int count;
  final PageController controller;
  final double horizontalPadding;
  final bool compact;
  final bool parallax;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    final stage = Semantics(
      image: true,
      label: slide.sceneLabel,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: FittedBox(
          alignment: const Alignment(0, 0.45),
          child: SizedBox(
            width: _Scene.width,
            height: _Scene.height,
            // A picture, described by the label above: its text keeps
            // its drawn size whatever the system text scale.
            child: MediaQuery.withNoTextScaling(child: slide.scene),
          ),
        ),
      ),
    );

    final scene =
        // The scene drifts slower than the page and fades at the edges,
        // so swiping feels layered rather than a flat slide.
        parallax
        ? AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final page =
                  controller.hasClients && controller.position.haveDimensions
                  ? controller.page ?? index.toDouble()
                  : index.toDouble();
              final delta = (index - page).clamp(-1.0, 1.0);
              final width = MediaQuery.sizeOf(context).width;
              return Opacity(
                opacity: 1 - delta.abs() * 0.7,
                child: Transform.translate(
                  offset: Offset(-delta * width * 0.35, 0),
                  child: child,
                ),
              );
            },
            child: stage,
          )
        : stage;

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(child: scene),
          SizedBox(height: compact ? NatiSpacing.sm : NatiSpacing.lg),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.5),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${(index + 1).toString().padLeft(2, '0')}  /  '
                      '${count.toString().padLeft(2, '0')}',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.accentText,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        text: '${slide.lead} ',
                        children: [
                          TextSpan(
                            text: slide.accent,
                            style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: colors.accentText,
                            ),
                          ),
                        ],
                      ),
                      style: textTheme.displayLarge?.copyWith(
                        fontSize: compact ? 36 : 44,
                        height: 1.0,
                        letterSpacing: -0.8,
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 14),
                    Text(
                      slide.body,
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? NatiSpacing.xs : NatiSpacing.md),
        ],
      ),
    );
  }
}

/// Segmented progress: the current step fills, earlier steps stay inked.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.count,
    required this.index,
    required this.onSelect,
  });

  final int count;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final duration = NatiMotion.effectiveDuration(context, NatiMotion.normal);

    return Row(
      children: List.generate(count, (i) {
        final color = i == index
            ? colors.accent
            : i < index
            ? colors.textPrimary
            : colors.borderStrong;
        return Expanded(
          child: Semantics(
            button: true,
            selected: i == index,
            label: 'Step ${i + 1} of $count',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: EdgeInsets.only(
                  right: i == count - 1 ? 0 : 6,
                  top: 10,
                  bottom: 10,
                ),
                child: AnimatedContainer(
                  duration: duration,
                  curve: NatiMotion.enterCurve,
                  height: 4,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: NatiRadii.borderPill,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Scenes. Each is laid out on a fixed 320 × 300 canvas and scaled to fit.
// ---------------------------------------------------------------------------

abstract final class _Scene {
  static const double width = 320;
  static const double height = 300;
}

List<BoxShadow> _lift(NatiColors colors, {double strength = 1}) {
  final ink = colors.inkDark;
  return [
    BoxShadow(
      color: ink.withValues(alpha: 0.10 * strength),
      blurRadius: 30,
      offset: const Offset(0, 16),
    ),
    BoxShadow(
      color: ink.withValues(alpha: 0.06 * strength),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];
}

TextStyle _serif(double size, Color color, {FontStyle? style}) => TextStyle(
  fontFamily: NatiTypography.serifFamily,
  fontFamilyFallback: const ['Georgia', 'serif'],
  fontSize: size,
  height: 1.0,
  letterSpacing: -0.4,
  fontStyle: style,
  color: color,
);

TextStyle _label(BuildContext context, Color color) =>
    Theme.of(context).textTheme.labelSmall!.copyWith(
      color: color,
      fontSize: 10,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w600,
    );

/// Shrinks a line of scene text instead of letting it overflow its row.
Widget _fit(Widget child, {Alignment alignment = Alignment.centerLeft}) =>
    Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: child,
      ),
    );

/// A quiet disc behind each scene to anchor it on the paper.
class _Halo extends StatelessWidget {
  const _Halo();

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    return Positioned.fill(
      child: Center(
        child: Container(
          width: 280,
          height: 280,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.surfaceMuted.withValues(alpha: 0.7),
            border: Border.all(color: colors.border),
          ),
        ),
      ),
    );
  }
}

// 1 · The ticket ------------------------------------------------------------

class _TicketScene extends StatelessWidget {
  const _TicketScene();

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        const _Halo(),
        Positioned(
          left: 46,
          right: 46,
          top: 6,
          height: 196,
          child: Transform.rotate(
            angle: 0.045,
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: NatiRadii.borderXl,
                border: Border.all(color: colors.borderStrong, width: 1.2),
              ),
              decoration: BoxDecoration(
                borderRadius: NatiRadii.borderXl,
                boxShadow: _lift(colors),
              ),
              child: ClipRRect(
                borderRadius: NatiRadii.borderXl,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: colors.productBackdrop,
                      child: Image.asset(
                        'assets/images/products/luxury_suv_ev.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.inkDark.withValues(alpha: 0.78),
                          borderRadius: NatiRadii.borderXs,
                        ),
                        child: Text(
                          'LOT 021',
                          style: _label(context, colors.onInkDark),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 16,
          height: 106,
          child: Transform.rotate(angle: -0.035, child: const _Ticket()),
        ),
      ],
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket();

  static const double stub = 96;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    // Inverts in dark mode so the stub always contrasts with the body.
    final stubColor = colors.textPrimary;
    final onStub = colors.surface;

    return CustomPaint(
      painter: _TicketPainter(
        body: colors.surface,
        stub: stubColor,
        perforation: colors.background,
        shadow: colors.inkDark,
        stubWidth: stub,
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ENTRY TICKET',
                    style: _label(context, colors.accentText),
                  ),
                  const Spacer(),
                  Text(
                    '2026 BYD Tang',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _serif(24, colors.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'One sealed bid  ·  GB-TKT-89241',
                    maxLines: 1,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textTertiary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: stub,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'ENTRY',
                  style: _label(context, onStub.withValues(alpha: 0.7)),
                ),
                const SizedBox(height: 6),
                Text('50', style: _serif(40, onStub)),
                const SizedBox(height: 2),
                Text(
                  'ETB',
                  style: textTheme.labelSmall?.copyWith(
                    color: onStub.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketPainter extends CustomPainter {
  const _TicketPainter({
    required this.body,
    required this.stub,
    required this.perforation,
    required this.shadow,
    required this.stubWidth,
  });

  final Color body;
  final Color stub;
  final Color perforation;
  final Color shadow;
  final double stubWidth;

  @override
  void paint(Canvas canvas, Size size) {
    const notch = 11.0;
    final split = size.width - stubWidth;
    final outline = Path.combine(
      PathOperation.difference,
      Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      ),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(split, 0), radius: notch))
        ..addOval(
          Rect.fromCircle(center: Offset(split, size.height), radius: notch),
        ),
    );

    canvas.drawShadow(outline, shadow.withValues(alpha: 0.45), 14, false);
    canvas.drawPath(outline, Paint()..color = body);

    canvas.save();
    canvas.clipPath(outline);
    canvas.drawRect(
      Rect.fromLTWH(split, 0, stubWidth, size.height),
      Paint()..color = stub,
    );
    canvas.restore();

    // Perforation: small punched holes down the tear line.
    final hole = Paint()..color = perforation;
    for (var y = notch + 8; y < size.height - notch - 4; y += 9) {
      canvas.drawCircle(Offset(split, y), 1.6, hole);
    }
  }

  @override
  bool shouldRepaint(_TicketPainter old) =>
      old.body != body || old.stub != stub || old.perforation != perforation;
}

// 2 · The sealed bid ----------------------------------------------------------

class _SealedBidScene extends StatelessWidget {
  const _SealedBidScene();

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        const _Halo(),
        Positioned(
          left: 24,
          right: 24,
          top: 22,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: NatiRadii.borderXl,
              boxShadow: _lift(colors),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(7, 5, 9, 5),
                      decoration: BoxDecoration(
                        color: colors.textPrimary,
                        borderRadius: NatiRadii.borderPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.lock,
                            size: 11,
                            color: colors.surface,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'SEALED',
                            style: _label(context, colors.surface),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _fit(
                      Text(
                        'Your bid',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                      alignment: Alignment.centerRight,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '12.34',
                          style: _serif(68, colors.textPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'ETB',
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.textTertiary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const _RangeRuler(value: 12.34),
              ],
            ),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 30,
          child: Transform.rotate(
            angle: -0.03,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
              decoration: BoxDecoration(
                color: colors.successTint,
                borderRadius: NatiRadii.borderPill,
                border: Border.all(
                  color: colors.success.withValues(alpha: 0.35),
                ),
                boxShadow: _lift(colors, strength: 0.6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.circleCheck,
                    size: 15,
                    color: colors.successText,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'After payment: currently unique',
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.onSuccessTint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RangeRuler extends StatelessWidget {
  const _RangeRuler({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final t = ((value - 0.01) / (99.99 - 0.01)).clamp(0.0, 1.0);
    final tick = textTheme.labelSmall?.copyWith(
      color: colors.textTertiary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final x = c.maxWidth * t;
            return SizedBox(
              height: 18,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Ticks every tenth of the range.
                  for (var i = 0; i <= 10; i++)
                    Positioned(
                      left: c.maxWidth * i / 10 - 0.5,
                      top: i % 5 == 0 ? 3 : 6,
                      child: Container(
                        width: 1,
                        height: i % 5 == 0 ? 12 : 6,
                        color: colors.borderStrong,
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 8.5,
                    child: Container(height: 1, color: colors.border),
                  ),
                  Positioned(
                    left: 0,
                    top: 8,
                    child: Container(width: x, height: 2, color: colors.accent),
                  ),
                  Positioned(
                    left: x - 7,
                    top: 2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.accent, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('0.01', style: tick),
            const Spacer(),
            Text('99.99', style: tick),
          ],
        ),
      ],
    );
  }
}

// 3 · The board at close ------------------------------------------------------

class _BoardScene extends StatelessWidget {
  const _BoardScene();

  // amount, how many people chose it
  static const _rows = [
    ('0.03', 3),
    ('0.05', 2),
    ('0.08', 1),
    ('0.11', 1),
    ('0.14', 4),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    // The first amount chosen exactly once.
    final winner = _rows.indexWhere((r) => r.$2 == 1);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        const _Halo(),
        Positioned(
          left: 30,
          right: 30,
          top: 8,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: NatiRadii.borderXl,
              boxShadow: _lift(colors),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 8),
                    _fit(
                      Text(
                        'AT CLOSE  ·  LOT 021',
                        style: _label(context, colors.accentText),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Chosen by',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _rows.length; i++)
                  _BoardRow(
                    amount: _rows[i].$1,
                    people: _rows[i].$2,
                    isWinner: i == winner,
                    isLast: i == _rows.length - 1,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BoardRow extends StatelessWidget {
  const _BoardRow({
    required this.amount,
    required this.people,
    required this.isWinner,
    required this.isLast,
  });

  final String amount;
  final int people;
  final bool isWinner;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final shared = people > 1;
    final amountColor = isWinner
        ? colors.accentText
        : shared
        ? colors.textTertiary
        : colors.textPrimary;

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isWinner ? colors.accentTint : null,
        borderRadius: isWinner ? NatiRadii.borderSm : null,
        border: isWinner || isLast
            ? null
            : Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(
              amount,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: _serif(24, amountColor).copyWith(
                decoration: shared ? TextDecoration.lineThrough : null,
                decorationColor: colors.textTertiary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          for (var i = 0; i < math.min(people, 4); i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isWinner
                    ? colors.accent
                    : shared
                    ? colors.borderStrong
                    : colors.textPrimary,
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: isWinner
                  ? Container(
                      padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: NatiRadii.borderPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.trophy,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text('WINS', style: _label(context, Colors.white)),
                        ],
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        shared ? '$people people' : 'unique, higher',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
