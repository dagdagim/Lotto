import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/painting.dart' as painting;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/app.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/providers/app_providers.dart';
import 'package:nati_lotto/core/theme/nati_typography.dart';
import 'package:nati_lotto/core/widgets/auction_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Override with `NATI_SCREENSHOT_DIR` to write captures elsewhere.
final String _outputDir =
    Platform.environment['NATI_SCREENSHOT_DIR'] ??
    r'C:\Users\dell\.gemini\antigravity\brain\56ae1f2d-2155-4da3-8fd0-7509049de4e3\screenshots';

Future<void> _loadRealFonts() async {
  final outfitRegular = await rootBundle.load(
    'assets/fonts/Outfit-Regular.ttf',
  );
  final outfitMedium = await rootBundle.load('assets/fonts/Outfit-Medium.ttf');
  final outfitSemiBold = await rootBundle.load(
    'assets/fonts/Outfit-SemiBold.ttf',
  );
  final outfitBold = await rootBundle.load('assets/fonts/Outfit-Bold.ttf');
  final outfitLoader = FontLoader('Outfit');
  outfitLoader.addFont(Future.value(outfitRegular));
  outfitLoader.addFont(Future.value(outfitMedium));
  outfitLoader.addFont(Future.value(outfitSemiBold));
  outfitLoader.addFont(Future.value(outfitBold));
  await outfitLoader.load();

  final serifLoader = FontLoader('InstrumentSerif')
    ..addFont(rootBundle.load('assets/fonts/InstrumentSerif-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/InstrumentSerif-Italic.ttf'));
  await serifLoader.load();

  final robotoRegular = await rootBundle.load(
    'assets/fonts/Roboto-Regular.ttf',
  );
  final robotoMedium = await rootBundle.load('assets/fonts/Roboto-Medium.ttf');
  final robotoBold = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
  final robotoLoader = FontLoader('Roboto');
  robotoLoader.addFont(Future.value(robotoRegular));
  robotoLoader.addFont(Future.value(robotoMedium));
  robotoLoader.addFont(Future.value(robotoBold));
  await robotoLoader.load();

  final lucideBytes = await rootBundle.load(
    'packages/lucide_icons_flutter/assets/lucide.ttf',
  );
  final lucideLoader = FontLoader('packages/lucide_icons_flutter/Lucide');
  lucideLoader.addFont(Future.value(lucideBytes));
  await lucideLoader.load();
}

Future<void> _precacheProductImages(
  WidgetTester tester,
  GlobalKey boundaryKey,
) async {
  final ctx = boundaryKey.currentContext;
  if (ctx == null) return;
  const images = [
    'assets/images/products/luxury_suv_ev.jpg',
    'assets/images/products/macbook_air_m3.jpg',
    'assets/images/products/byd_dolphin_ev.jpg',
    'assets/images/products/iphone_16_pro_max.jpg',
    'assets/images/products/iphone_lineup.jpg',
    'assets/images/products/ps5_slim.jpg',
    'assets/images/products/electric_scooter.jpg',
    'assets/images/products/espresso_machine.jpg',
    'assets/images/products/oled_tv_65.jpg',
    'assets/images/products/chronograph_watch.jpg',
  ];
  await tester.runAsync(() async {
    for (final path in images) {
      await precacheImage(AssetImage(path), ctx);
    }
  });
  await tester.pump();
}

Future<void> _captureScreen(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;
    final dir = Directory(_outputDir);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final file = File('${dir.path}\\$filename');
    file.writeAsBytesSync(byteData.buffer.asUint8List());
  });
}

Future<Widget> _buildApp({
  required GlobalKey boundaryKey,
  bool onboardingDone = true,
  bool demoSignedIn = true,
  bool darkMode = false,
}) async {
  NatiTypography.configureFontPolicy(allowRuntimeFetching: false);
  SharedPreferences.setMockInitialValues({
    'nati_onboarding_completed': onboardingDone,
    'nati_demo_signed_in': demoSignedIn,
    'nati_theme_mode': darkMode ? 'dark' : 'light',
  });
  final prefs = await SharedPreferences.getInstance();

  return RepaintBoundary(
    key: boundaryKey,
    child: ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            apiBaseUrl: '',
            supabaseUrl: '',
            supabaseAnonKey: '',
            useDemoData: true,
            environmentName: 'preview',
          ),
        ),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const NatiLottoApp(),
    ),
  );
}

void main() {
  testWidgets('Render and save screenshots of major Geez Bid screens', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await _loadRealFonts();
    });
    // Render real blurred shadows instead of the test default solid blocks.
    painting.debugDisableShadows = false;

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // 1. Onboarding & Auth flow
    final authBoundary = GlobalKey();
    await tester.pumpWidget(
      await _buildApp(
        boundaryKey: authBoundary,
        onboardingDone: false,
        demoSignedIn: false,
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await _captureScreen(tester, authBoundary, '01_onboarding.png');

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '02_auth.png');

    // 2. Home, Auctions, Detail, Checkout, Bid Success, My Bids, Winners
    // Email sign-in (demo repository accepts any 8+ char password).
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
    await _precacheProductImages(tester, authBoundary);
    await _captureScreen(tester, authBoundary, '03_home.png');

    final flashHeader = find.text('Flash');
    await tester.ensureVisible(flashHeader);
    await tester.ensureVisible(find.byType(FlashShowcaseAuctionCard).first);
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '11_home_flash.png');

    await tester.tap(find.text('Auctions'));
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '04_auctions.png');

    final macbook = find
        .textContaining(RegExp('MacBook Air', caseSensitive: false))
        .first;
    await tester.ensureVisible(macbook);
    await tester.pumpAndSettle();
    await tester.tap(macbook);
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '05_auction_detail.png');

    await tester.tap(find.textContaining('Choose Bid & Pay'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '4.56');
    await tester.pump();
    await _captureScreen(tester, authBoundary, '06_bid_checkout.png');

    final payBtn = find.text('Pay 50 ETB');
    await tester.ensureVisible(payBtn);
    await tester.tap(payBtn);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await _captureScreen(tester, authBoundary, '07_bid_success.png');

    await tester.tap(find.text('View in My Bids'));
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '08_my_bids.png');

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final winnersTile = find.text('Official Winners');
    await tester.ensureVisible(winnersTile);
    await tester.pumpAndSettle();
    await tester.tap(winnersTile);
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '09_winners.png');

    await tester.pageBack();
    await tester.pumpAndSettle();
    final darkSwitch = find.text('Dark Appearance');
    await tester.ensureVisible(darkSwitch);
    await tester.pumpAndSettle();
    await tester.tap(darkSwitch);
    await tester.pumpAndSettle();
    await _captureScreen(tester, authBoundary, '10_profile_dark.png');

    painting.debugDisableShadows = true;
    expect(Directory(_outputDir).existsSync(), isTrue);
  });
}
