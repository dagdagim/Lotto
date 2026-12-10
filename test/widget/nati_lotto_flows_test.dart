import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/app.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/providers/app_providers.dart';
import 'package:nati_lotto/core/routing/app_router.dart';
import 'package:nati_lotto/core/theme/nati_typography.dart';
import 'package:nati_lotto/core/widgets/auction_card.dart';
import 'package:nati_lotto/core/widgets/nati_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderScope> buildTestApp({
  bool onboardingDone = true,
  bool demoSignedIn = true,
}) async {
  NatiTypography.configureFontPolicy(allowRuntimeFetching: false);
  SharedPreferences.setMockInitialValues({
    'nati_onboarding_completed': onboardingDone,
    'nati_demo_signed_in': demoSignedIn,
  });
  final prefs = await SharedPreferences.getInstance();

  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(
          apiBaseUrl: '',
          supabaseUrl: '',
          supabaseAnonKey: '',
          useDemoData: true,
          environmentName: 'test',
        ),
      ),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: const NatiLottoApp(),
  );
}

void main() {
  testWidgets('checkout purchases multiple distinct tickets in one payment', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final app = await buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NatiLottoApp)),
    );
    container.read(goRouterProvider).go('/auctions/auc_macbook_m3/bid');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add another ticket (1/10)'));
    await tester.pumpAndSettle();
    final bidFields = find.byType(TextFormField);
    expect(bidFields, findsNWidgets(2));
    final firstTicketCard = find
        .ancestor(of: bidFields.first, matching: find.byType(NatiCard))
        .first;
    expect(tester.getSize(firstTicketCard).height, lessThan(90));
    await tester.enterText(bidFields.at(0), '7.77');
    await tester.enterText(bidFields.at(1), '8.88');
    await tester.pumpAndSettle();

    final payButton = find.text('Pay 100 ETB');
    await tester.ensureVisible(payButton);
    await tester.tap(payButton);
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('2 Tickets Issued & Bids Accepted'), findsOneWidget);
    expect(find.text('Your tickets'), findsOneWidget);
    expect(find.text('100.00 ETB (Chapa Instant Pay)'), findsOneWidget);
  });

  testWidgets('ten ticket inputs remain compact and respect the limit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final app = await buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NatiLottoApp)),
    );
    container.read(goRouterProvider).go('/auctions/auc_macbook_m3/bid');
    await tester.pumpAndSettle();

    for (var count = 1; count < 10; count++) {
      final addTicket = find.textContaining('Add another ticket');
      await tester.ensureVisible(addTicket);
      await tester.tap(addTicket);
      await tester.pumpAndSettle();
    }

    final bidFields = find.byType(TextFormField);
    expect(bidFields, findsNWidgets(10));
    expect(find.text('Maximum 10 tickets'), findsOneWidget);
    final lastTicketCard = find
        .ancestor(of: bidFields.last, matching: find.byType(NatiCard))
        .first;
    expect(tester.getSize(lastTicketCard).height, lessThan(90));
  });

  testWidgets(
    'Onboarding -> Auth -> Home -> Detail -> Checkout hides uniqueness pre-payment and reveals post-acceptance',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final app = await buildTestApp(
        onboardingDone: false,
        demoSignedIn: false,
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Onboarding 3 slides -> Get Started.
      expect(find.textContaining('One ticket,'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      // Auth screen -> email sign-in (demo repository accepts any 8+ char password).
      expect(find.text('Welcome to Nati Lotto'), findsOneWidget);
      await tester.tap(find.text('Email'));
      await tester.pumpAndSettle();
      // "Get Started" opens the form in create-account mode.
      final toSignIn = find.text('Already have an account? Sign In');
      await tester.ensureVisible(toSignIn);
      await tester.tap(toSignIn);
      await tester.pumpAndSettle();
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(0), 'dawit.tadesse@example.et');
      await tester.enterText(fields.at(1), 'DemoUser123');
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      // Home -> Super Bid above Live right now -> Flash above My bids -> Detail.
      expect(find.byType(SuperBidShowcaseCard), findsWidgets);
      expect(find.byType(FlashShowcaseAuctionCard), findsWidgets);
      final superY = tester.getTopLeft(find.text('Super Bid')).dy;
      final liveY = tester.getTopLeft(find.text('Live right now')).dy;
      final flashY = tester.getTopLeft(find.text('Flash')).dy;
      final myBidsY = tester.getTopLeft(find.text('My bids')).dy;
      expect(superY, lessThan(liveY));
      expect(liveY, lessThan(flashY));
      expect(flashY, lessThan(myBidsY));
      expect(
        find.textContaining(RegExp('MacBook Air', caseSensitive: false)),
        findsWidgets,
      );
      expect(find.text('1.35 ETB'), findsOneWidget);
      expect(find.text('2.40 ETB'), findsOneWidget);
      final showcaseCard = find.byType(LiveShowcaseAuctionCard).first;
      await tester.ensureVisible(showcaseCard);
      await tester.pumpAndSettle();
      await tester.tap(showcaseCard);
      await tester.pumpAndSettle();

      // Auction Detail: must NEVER expose pre-submission uniqueness/frequency.
      // The only statuses allowed are the member's own paid tickets, inside
      // the "Your bid(s) on this prize" card.
      final yourBids = find.ancestor(
        of: find.textContaining('on this prize'),
        matching: find.byType(NatiCard),
      );
      for (final label in ['CURRENTLY UNIQUE', 'DUPLICATE']) {
        final everywhere = find.text(label).evaluate().length;
        final inCard = yourBids.evaluate().isEmpty
            ? 0
            : find
                  .descendant(of: yourBids.first, matching: find.text(label))
                  .evaluate()
                  .length;
        expect(everywhere, inCard, reason: '$label outside Your bids card');
      }
      expect(find.text('Sealed Bid Integrity'), findsOneWidget);
      final chooseBidBtn = find.textContaining('Choose Bid & Pay');
      expect(tester.getSize(chooseBidBtn).height, lessThan(60));

      await tester.tap(chooseBidBtn);
      await tester.pumpAndSettle();

      // Boundary validation checks on checkout form.
      final bidField = find.byType(TextFormField).first;
      await tester.enterText(bidField, '0.00');
      await tester.pump();
      expect(find.text('Bid must be from 0.01 to 99.99 ETB.'), findsOneWidget);

      await tester.enterText(bidField, '1.3');
      await tester.pump();
      expect(
        find.text('Use two decimal places (e.g. 0.01, 1.35, or 99.99).'),
        findsOneWidget,
      );

      // Valid unique bid 4.56: ensure no uniqueness indicator shown BEFORE Pay.
      await tester.enterText(bidField, '4.56');
      await tester.pump();
      expect(find.text('CURRENTLY UNIQUE'), findsNothing);
      expect(find.text('DUPLICATE'), findsNothing);

      // Submit Pay 50 ETB.
      final payButton = find.text('Pay 50 ETB');
      await tester.ensureVisible(payButton);
      await tester.tap(payButton);
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // Bid Success reveals post-acceptance status!
      expect(find.text('Ticket Issued & Bid Accepted'), findsOneWidget);
      expect(find.text('4.56 ETB'), findsOneWidget);
      expect(find.text('CURRENTLY UNIQUE'), findsOneWidget);
    },
  );

  testWidgets(
    'My Bids shows unique -> duplicate transition and Profile dark-mode toggle works',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final app = await buildTestApp();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      await tester.tap(find.text('My Bids'));
      await tester.pumpAndSettle();

      expect(find.text('CURRENTLY UNIQUE'), findsOneWidget);
      final simBtn = find.textContaining('Simulate Competitor Duplicate');
      await tester.ensureVisible(simBtn);
      await tester.tap(simBtn);
      await tester.pumpAndSettle();

      expect(find.text('CURRENTLY UNIQUE'), findsNothing);
      expect(find.text('DUPLICATE'), findsAtLeastNWidgets(2));

      // Profile -> Dark mode switch & Support navigation.
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Dawit Tadesse'), findsOneWidget);
      final darkSwitch = find.text('Dark Appearance');
      await tester.ensureVisible(darkSwitch);
      await tester.pumpAndSettle();
      await tester.tap(darkSwitch);
      await tester.pumpAndSettle();

      final scaffoldContext = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(scaffoldContext).brightness, Brightness.dark);
    },
  );

  testWidgets(
    'Responsive tablet layout & 1.5x text scaling render cleanly without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final app = await buildTestApp();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NatiBottomNavBar), findsNothing);

      // Visit Auctions catalog and test Super Bid + Flash filters.
      await tester.tap(find.text('Auctions'));
      await tester.pumpAndSettle();
      expect(find.text('Live Now'), findsWidgets);
      // Queued Super Bid stays hidden until the live one finishes.
      expect(find.text('BYD Dolphin City EV Hatchback'), findsNothing);
      await tester.tap(find.text('Super Bid'));
      await tester.pumpAndSettle();
      expect(find.text('2026 BYD Tang Flagship EV SUV'), findsOneWidget);
      expect(find.text('iPhone 16 Pro Max 256GB'), findsNothing);
      await tester.tap(find.text('Flash ≤ 2d'));
      await tester.pumpAndSettle();
      expect(find.text('BYD Dolphin City EV Hatchback'), findsNothing);
      expect(find.text('iPhone 16 Pro Max 256GB'), findsOneWidget);
    },
  );

  testWidgets(
    'Small 375px phone viewport renders Home, Notifications, Winners, and Support cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(375, 667);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final app = await buildTestApp();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.byType(NatiBottomNavBar), findsOneWidget);

      // Open Notifications.
      await tester.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);

      // Go back -> Profile -> Winners -> Support.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      final winnersTile = find.text('Official Winners');
      await tester.ensureVisible(winnersTile);
      await tester.pumpAndSettle();
      await tester.tap(winnersTile);
      await tester.pumpAndSettle();
      expect(find.text('Official Winners'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      final supportTile = find.text('Help & Support');
      await tester.ensureVisible(supportTile);
      await tester.pumpAndSettle();
      await tester.tap(supportTile);
      await tester.pumpAndSettle();
      expect(find.text('Frequently Asked Questions'), findsOneWidget);
    },
  );
}
