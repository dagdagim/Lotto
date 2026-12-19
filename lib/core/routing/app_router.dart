import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/auctions/presentation/screens/auction_detail_screen.dart';
import '../../features/auctions/presentation/screens/auctions_screen.dart';
import '../../features/auctions/presentation/screens/home_screen.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/auth/presentation/screens/complete_phone_profile_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/onboarding_screen.dart';
import '../../features/auth/presentation/screens/otp_verification_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/bidding/domain/models/payment_intent.dart';
import '../../features/bidding/presentation/screens/bid_checkout_screen.dart';
import '../../features/bidding/presentation/screens/bid_success_screen.dart';
import '../../features/bidding/presentation/screens/my_bids_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/presentation/screens/legal_document_screen.dart';
import '../../features/profile/presentation/screens/payment_history_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/support/presentation/screens/support_screen.dart';
import '../../features/wallet/presentation/screens/deposit_screen.dart';
import '../../features/wallet/presentation/screens/wallet_screen.dart';
import '../../features/winners/presentation/screens/winners_screen.dart';
import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../widgets/nati_brand_mark.dart';
import '../push/push_gate.dart';
import '../update/app_update.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// A route whose page is a material_ui [MaterialPage]. go_router only builds
/// Material pages (with their slide-in transitions) when it finds the legacy
/// `package:flutter/material.dart` MaterialApp, so without this every screen
/// would appear without a transition.
GoRoute _route({
  required String path,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  GlobalKey<NavigatorState>? parentNavigatorKey,
  List<RouteBase> routes = const <RouteBase>[],
}) {
  return GoRoute(
    path: path,
    parentNavigatorKey: parentNavigatorKey,
    routes: routes,
    pageBuilder: (context, state) =>
        _materialPage(state, builder(context, state)),
  );
}

Page<void> _materialPage(GoRouterState state, Widget child) {
  return MaterialPage<void>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{
      ...state.pathParameters,
      ...state.uri.queryParameters,
    },
    restorationId: state.pageKey.value,
    child: child,
  );
}

final goRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    // A cold start on a deep link (a browser refresh, or the payment return
    // page's "Open Geez Bid" link to #/my-bids) skips the splash screen,
    // which is where the saved session is restored. Route through it first;
    // it forwards to the requested page once the session is known.
    redirect: (context, state) {
      // Telegram launches the Mini App with its data after "#", which the
      // hash router would read as a page; Telegram's script has kept it.
      if (state.uri.toString().contains('tgWebApp')) return '/';
      if (ref.read(authControllerProvider).isInitialized) return null;
      if (state.uri.path == '/') return null;
      return Uri(
        path: '/',
        queryParameters: {'from': state.uri.toString()},
      ).toString();
    },
    errorPageBuilder: (context, state) =>
        _materialPage(state, const _PageNotFound()),
    routes: [
      _route(path: '/', builder: (context, state) => const SplashScreen()),
      _route(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      _route(
        path: '/auth',
        builder: (context, state) {
          final mode = state.uri.queryParameters['mode'];
          return AuthScreen(initialSignIn: mode != 'register');
        },
        routes: [
          _route(
            path: 'complete-profile',
            builder: (context, state) => const CompletePhoneProfileScreen(),
          ),
          _route(
            path: 'otp',
            builder: (context, state) {
              final phone =
                  state.uri.queryParameters['phone'] ?? '+251911000000';
              return OtpVerificationScreen(phoneE164: phone);
            },
          ),
          _route(
            path: 'forgot-password',
            builder: (context, state) => const ForgotPasswordScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return PushGate(
            child: UpdateGate(
              child: NatiShellScaffold(navigationShell: navigationShell),
            ),
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              _route(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _route(
                path: '/auctions',
                builder: (context, state) => const AuctionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _route(
                path: '/my-bids',
                builder: (context, state) => const MyBidsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _route(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      _route(
        path: '/auctions/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final hero = state.uri.queryParameters['hero'];
          return AuctionDetailScreen(auctionId: id, heroTag: hero);
        },
        routes: [
          _route(
            path: 'bid',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return BidCheckoutScreen(
                auctionId: id,
                resumeIntentId: state.uri.queryParameters['resume'],
              );
            },
          ),
          _route(
            path: 'success',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is BidBatchSubmissionResult) {
                return BidSuccessScreen(result: extra);
              }
              if (extra is BidSubmissionResult) {
                return BidSuccessScreen(
                  result: BidBatchSubmissionResult.fromSingle(extra),
                );
              }
              return const MyBidsScreen();
            },
          ),
        ],
      ),
      _route(
        path: '/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      _route(
        path: '/winners',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const WinnersScreen(),
      ),
      _route(
        path: '/support',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SupportScreen(),
      ),
      _route(
        path: '/wallet',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const WalletScreen(),
        routes: [
          _route(
            path: 'deposit',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => DepositScreen(
              suggestedAmountEtb: int.tryParse(
                state.uri.queryParameters['amount'] ?? '',
              ),
            ),
          ),
        ],
      ),
      _route(
        path: '/profile/payments',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PaymentHistoryScreen(),
      ),
      _route(
        path: '/profile/terms',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const LegalDocumentScreen(kind: LegalDocumentKind.terms),
      ),
      _route(
        path: '/profile/privacy',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const LegalDocumentScreen(kind: LegalDocumentKind.privacy),
      ),
    ],
  );
});

class NatiShellScaffold extends StatelessWidget {
  const NatiShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTapDestination(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = NatiSpacing.isExpanded(width);

    const destinations = [
      (icon: LucideIcons.house, label: 'Home'),
      (icon: LucideIcons.layoutGrid, label: 'Auctions'),
      (icon: LucideIcons.ticket, label: 'My Bids'),
      (icon: LucideIcons.user, label: 'Profile'),
    ];

    if (useRail) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onTapDestination,
                labelType: NavigationRailLabelType.all,
                leading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: NatiSpacing.md),
                  child: NatiBrandMark(size: 40, useCompactIcon: true),
                ),
                destinations: destinations
                    .map(
                      (d) => NavigationRailDestination(
                        icon: Icon(d.icon),
                        label: Text(d.label),
                      ),
                    )
                    .toList(),
              ),
              VerticalDivider(width: 1, color: colors.border),
              Expanded(child: navigationShell),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NatiBottomNavBar(
        currentIndex: navigationShell.currentIndex,
        destinations: destinations,
        onTap: _onTapDestination,
      ),
    );
  }
}

/// Paper tab bar: hairline top rule, a short vermilion bar marks the active
/// destination; icons and labels stay ink.
class NatiBottomNavBar extends StatelessWidget {
  const NatiBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onTap,
  });

  final int currentIndex;
  final List<({IconData icon, String label})> destinations;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final duration = NatiMotion.effectiveDuration(context, NatiMotion.normal);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NatiSpacing.xs),
          child: Row(
            children: List.generate(destinations.length, (i) {
              final item = destinations[i];
              final selected = i == currentIndex;
              final fg = selected ? colors.textPrimary : colors.textTertiary;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: item.label,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: duration,
                            curve: NatiMotion.enterCurve,
                            width: selected ? 22 : 0,
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 9),
                          Icon(item.icon, size: 21, color: fg),
                          const SizedBox(height: 4),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 11.5,
                              color: fg,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _PageNotFound extends StatelessWidget {
  const _PageNotFound();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Page not found',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/home'),
                child: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
