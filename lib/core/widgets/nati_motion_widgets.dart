import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import 'nati_product_image.dart';

/// Material's curved hero flight. go_router picks it only for the legacy
/// MaterialApp, so heroes in this app ask for it themselves.
RectTween natiHeroRectTween(Rect? begin, Rect? end) =>
    MaterialRectArcTween(begin: begin, end: end);

/// Interactive 3D product stage with gentle hover levitation, dynamic studio
/// ground shadow, and finger-drag 3D perspective rotation (`Matrix4`).
/// Respects system reduced-motion settings automatically.
class Nati3DProductStage extends StatefulWidget {
  const Nati3DProductStage({
    super.key,
    required this.imageAssetOrUrl,
    required this.semanticLabel,
    this.heroTag,
    this.height = 336,
  });

  final String imageAssetOrUrl;
  final String semanticLabel;
  final String? heroTag;
  final double height;

  @override
  State<Nati3DProductStage> createState() => _Nati3DProductStageState();
}

class _Nati3DProductStageState extends State<Nati3DProductStage>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _resetCtrl;
  double _yaw = 0;
  double _pitch = 0;
  double _startYaw = 0;
  double _startPitch = 0;
  bool _hasInteracted = false;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();

    _resetCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 420),
        )..addListener(() {
          final t = Curves.easeOutBack.transform(_resetCtrl.value);
          setState(() {
            _yaw = _startYaw * (1 - t);
            _pitch = _startPitch * (1 - t);
          });
        });
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _resetCtrl.dispose();
    super.dispose();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (NatiMotion.isReducedMotion(context)) return;
    _resetCtrl.stop();
    setState(() {
      _hasInteracted = true;
      _yaw = (_yaw - details.delta.dx * 0.008).clamp(-0.34, 0.34);
      _pitch = (_pitch + details.delta.dy * 0.006).clamp(-0.22, 0.22);
    });
  }

  void _onPanEnd(DragEndDetails _) {
    _startYaw = _yaw;
    _startPitch = _pitch;
    _resetCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final reducedMotion = NatiMotion.isReducedMotion(context);

    final image = NatiProductImage(
      assetOrUrl: widget.imageAssetOrUrl,
      semanticLabel: widget.semanticLabel,
      aspectRatio: 4 / 3,
      borderRadius: NatiRadii.borderLg,
    );

    final heroImage = widget.heroTag != null
        ? Hero(
            tag: widget.heroTag!,
            createRectTween: natiHeroRectTween,
            child: image,
          )
        : image;

    return GestureDetector(
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      child: Container(
        height: widget.height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.productBackdrop, colors.background],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft elliptical 3D floor pedestal ring & shadow
            AnimatedBuilder(
              animation: _floatCtrl,
              builder: (context, _) {
                final wave = reducedMotion
                    ? 0.0
                    : math.sin(_floatCtrl.value * math.pi);
                final scaleShadow = 1.0 - wave * 0.06;
                return Positioned(
                  bottom: 28,
                  child: Transform.scale(
                    scaleX: scaleShadow,
                    child: Container(
                      width: 210,
                      height: 24,
                      decoration: BoxDecoration(
                        borderRadius: NatiRadii.borderPill,
                        border: Border.all(
                          color: colors.borderStrong.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.inkDark.withValues(
                              alpha: 0.10 - wave * 0.03,
                            ),
                            blurRadius: 18 + wave * 6,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            // Floating 3D-tilted product showcase
            AnimatedBuilder(
              animation: _floatCtrl,
              builder: (context, child) {
                final floatDy = reducedMotion
                    ? 0.0
                    : -4.5 * math.sin(_floatCtrl.value * math.pi);
                final autoIdleYaw = reducedMotion || _hasInteracted
                    ? 0.0
                    : 0.14 *
                          math.sin(_floatCtrl.value * math.pi * 2) *
                          (1 - _floatCtrl.value);

                final matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0014)
                  ..rotateX(_pitch)
                  ..rotateY(_yaw + autoIdleYaw);

                return Transform.translate(
                  offset: Offset(0, floatDy - 8),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: matrix,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(38, 18, 38, 54),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: NatiRadii.borderLg,
                          boxShadow: [
                            BoxShadow(
                              color: colors.inkDark.withValues(alpha: 0.14),
                              blurRadius: 28,
                              offset: Offset(_yaw * -24, 16),
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: heroImage,
            ),
            // Minimal subtle 3D drag affordance pill
            Positioned(
              bottom: 12,
              child: AnimatedOpacity(
                opacity: _hasInteracted ? 0.45 : 0.85,
                duration: NatiMotion.fast,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.92),
                    borderRadius: NatiRadii.borderPill,
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.moveHorizontal,
                        size: 13,
                        color: colors.accentText,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Drag for 3D',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive 3D perspective card for verified ticket confirmation: animates
/// in with a crisp 3D unfold and supports finger drag tilt + glossy sheen.
class NatiInteractiveTicket3D extends StatefulWidget {
  const NatiInteractiveTicket3D({super.key, required this.child});

  final Widget child;

  @override
  State<NatiInteractiveTicket3D> createState() =>
      _NatiInteractiveTicket3DState();
}

class _NatiInteractiveTicket3DState extends State<NatiInteractiveTicket3D>
    with TickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final AnimationController _springCtrl;
  double _yaw = 0;
  double _pitch = 0;
  double _startYaw = 0;
  double _startPitch = 0;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();

    _springCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 360),
        )..addListener(() {
          final t = Curves.easeOutCubic.transform(_springCtrl.value);
          setState(() {
            _yaw = _startYaw * (1 - t);
            _pitch = _startPitch * (1 - t);
          });
        });
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _springCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = NatiMotion.isReducedMotion(context);

    return GestureDetector(
      onPanUpdate: (d) {
        if (reducedMotion) return;
        _springCtrl.stop();
        setState(() {
          _yaw = (_yaw - d.delta.dx * 0.005).clamp(-0.22, 0.22);
          _pitch = (_pitch + d.delta.dy * 0.005).clamp(-0.18, 0.18);
        });
      },
      onPanEnd: (_) {
        _startYaw = _yaw;
        _startPitch = _pitch;
        _springCtrl.forward(from: 0);
      },
      child: AnimatedBuilder(
        animation: _enterCtrl,
        builder: (context, child) {
          final enterT = reducedMotion
              ? 1.0
              : Curves.easeOutBack.transform(_enterCtrl.value.clamp(0.0, 1.0));
          final introPitch = (1 - enterT) * 0.32;
          final scale = 0.94 + enterT * 0.06;

          final matrix = Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(_pitch + introPitch)
            ..rotateY(_yaw);

          return Transform.scale(
            scale: scale,
            child: Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Subtle spring press-scale wrapper making cards feel alive under touch.
class NatiTapScale extends StatefulWidget {
  const NatiTapScale({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<NatiTapScale> createState() => _NatiTapScaleState();
}

class _NatiTapScaleState extends State<NatiTapScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final duration = NatiMotion.effectiveDuration(context, NatiMotion.fast);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Smooth staggered upward fade-in entrance for sections and list elements.
class NatiAppearMotion extends StatefulWidget {
  const NatiAppearMotion({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<NatiAppearMotion> createState() => _NatiAppearMotionState();
}

class _NatiAppearMotionState extends State<NatiAppearMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (NatiMotion.isReducedMotion(context)) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_ctrl.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
