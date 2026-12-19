import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/nati_colors.dart';
import '../../../../core/theme/nati_spacing.dart';
import '../../../../core/widgets/nati_logo_loader.dart';
import '../providers/auth_controller.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: NatiMotion.enterCurve,
    );
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: NatiMotion.enterCurve),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    final reducedMotion = NatiMotion.isReducedMotion(context);
    if (reducedMotion) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }

    final started = Stopwatch()..start();
    await ref.read(authControllerProvider.notifier).bootstrap();
    if (!reducedMotion) {
      // Let the logo finish assembling and ping once before moving on.
      final rest = const Duration(milliseconds: 1400) - started.elapsed;
      if (rest > Duration.zero) await Future<void>.delayed(rest);
    }

    if (!mounted || _navigated) return;
    _navigated = true;

    final auth = ref.read(authControllerProvider);
    final from = _requestedPage(GoRouterState.of(context).uri);
    final pending = auth.isAuthenticated && ref.read(useRemoteApiProvider)
        ? ref.read(pendingPaymentStoreProvider).read()
        : null;
    if (pending != null && from == null && !auth.user!.needsProfileCompletion) {
      // Android closed the app while the member was paying on Chapa: reopen
      // Place Your Bid, which finishes the payment and shows the ticket.
      GoRouter.of(context)
        ..go('/home')
        ..push(
          Uri(
            path: '/auctions/${pending.auctionId}/bid',
            queryParameters: {'resume': pending.intentId},
          ).toString(),
        );
      return;
    }
    if (auth.isAuthenticated) {
      context.go(
        auth.user!.needsProfileCompletion
            ? '/auth/complete-profile'
            : from ?? '/home',
      );
    } else if (!auth.hasCompletedOnboarding) {
      context.go('/onboarding');
    } else {
      context.go('/auth');
    }
  }

  /// The in-app page a deep link asked for, if it is safe to forward to.
  static String? _requestedPage(Uri uri) {
    final from = uri.queryParameters['from'];
    if (from == null || !from.startsWith('/') || from.startsWith('//')) {
      return null;
    }
    if (from == '/' || from.startsWith('/auth') || from == '/onboarding') {
      return null;
    }
    return from;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.inkDark,
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _opacity,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const NatiLogoLoader(
                    size: 76,
                    intro: true,
                    semanticLabel: 'Geez Bid is starting',
                  ),
                  const SizedBox(height: NatiSpacing.xxs),
                  Text(
                    'Geez Bid',
                    style: textTheme.displayLarge?.copyWith(
                      color: colors.onInkDark,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Lowest Unique Bid Auctions',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onInkDark.withValues(alpha: 0.72),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
