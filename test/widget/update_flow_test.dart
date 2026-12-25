import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/theme/nati_theme.dart';
import 'package:nati_lotto/core/update/apk_updater.dart';
import 'package:nati_lotto/core/update/app_update.dart';
import 'package:nati_lotto/core/update/update_progress_scene.dart';

/// Stands in for the Android download and installer.
class _FakeUpdater implements ApkUpdater {
  Completer<String>? pending;
  void Function(int, int)? progress;
  bool allowInstall = true;
  bool installOpens = true;
  Object? failWith;
  final installs = <String>[];
  var settingsOpened = 0;

  @override
  Future<String> download({
    required String url,
    required int build,
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) {
    if (failWith != null) return Future.error(failWith!);
    progress = onProgress;
    final completer = pending = Completer<String>();
    cancelToken?.whenCancel.then((e) {
      if (!completer.isCompleted) completer.completeError(e);
    });
    return completer.future;
  }

  @override
  Future<bool> canInstall() async => allowInstall;

  @override
  Future<void> openInstallSettings() async => settingsOpened++;

  @override
  Future<bool> install(String path) async {
    installs.add(path);
    return installOpens;
  }
}

const _release = AppRelease(
  version: '1.0.6',
  build: 7,
  url: 'https://nati-lotto.vercel.app/nati-lotto.apk',
  notes: ['Updates download inside the app'],
);

Future<void> _pumpFlow(WidgetTester tester, _FakeUpdater fake) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apkUpdaterProvider.overrideWithValue(fake)],
      child: MaterialApp(
        theme: NatiTheme.light(),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: UpdateFlow(release: _release, festive: true),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('downloads in the app, fills the jar, then opens the installer', (
    tester,
  ) async {
    final fake = _FakeUpdater();
    await _pumpFlow(tester, fake);
    expect(find.text('Updates download inside the app'), findsOneWidget);

    await tester.tap(find.text('Download update'));
    await tester.pump();
    expect(find.byType(UpdateProgressScene), findsOneWidget);
    expect(find.text('Downloading Geez Bid 1.0.6'), findsOneWidget);
    expect(find.text('Merry Christmas · መልካም ገና'), findsOneWidget);

    const total = 24 * 1024 * 1024;
    fake.progress!(total ~/ 2, total);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('12.0 of 24.0 MB'), findsOneWidget);
    expect(find.bySemanticsLabel('Downloaded 50%'), findsOneWidget);

    fake.progress!(total, total);
    fake.pending!.complete('/cache/updates/geez-bid-7.apk');
    await tester.pump();
    expect(find.text('Download complete'), findsOneWidget);
    expect(find.bySemanticsLabel('Downloaded 100%'), findsOneWidget);
    expect(fake.installs, isEmpty); // waits for the jar to fill first

    await tester.pump(const Duration(milliseconds: 1500));
    expect(fake.installs, ['/cache/updates/geez-bid-7.apk']);
    expect(find.text('Ready to install'), findsOneWidget);

    // Closed the installer by mistake: one tap brings it back.
    await tester.tap(find.text('Install update'));
    await tester.pump();
    expect(fake.installs, hasLength(2));
  });

  testWidgets('asks for the install permission, then carries on by itself', (
    tester,
  ) async {
    final fake = _FakeUpdater()..allowInstall = false;
    await _pumpFlow(tester, fake);
    await tester.tap(find.text('Download update'));
    await tester.pump();
    fake.pending!.complete('/cache/updates/geez-bid-7.apk');
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('One more step'), findsOneWidget);
    expect(fake.installs, isEmpty);
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(fake.settingsOpened, 1);

    // The member allows it and comes back to the app. Android can resume
    // the app twice in a row here; the installer still opens only once.
    fake.allowInstall = true;
    for (var i = 0; i < 2; i++) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
    await tester.pump();
    await tester.pump();
    expect(fake.installs, ['/cache/updates/geez-bid-7.apk']);
    expect(find.text('Ready to install'), findsOneWidget);
  });

  testWidgets('a failed download offers a retry and the browser', (
    tester,
  ) async {
    final fake = _FakeUpdater()
      ..failWith = DioException(
        requestOptions: RequestOptions(path: _release.url),
        type: DioExceptionType.connectionError,
      );
    await _pumpFlow(tester, fake);
    await tester.tap(find.text('Download update'));
    await tester.pump();
    await tester.pump();
    expect(find.text("The download didn't finish"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Download in the browser'), findsOneWidget);

    fake.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.text('Downloading Geez Bid 1.0.6'), findsOneWidget);
  });

  testWidgets('cancel stops the download and goes back to the offer', (
    tester,
  ) async {
    final fake = _FakeUpdater();
    await _pumpFlow(tester, fake);
    await tester.tap(find.text('Download update'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Download update'), findsOneWidget);
    expect(fake.installs, isEmpty);
  });

  test('Christmas look runs from 20 December to 8 January', () {
    expect(isFestiveSeason(DateTime(2026, 12, 19)), isFalse);
    expect(isFestiveSeason(DateTime(2026, 12, 20)), isTrue);
    expect(isFestiveSeason(DateTime(2026, 12, 25)), isTrue);
    expect(isFestiveSeason(DateTime(2027, 1, 7)), isTrue); // Genna
    expect(isFestiveSeason(DateTime(2027, 1, 9)), isFalse);
    expect(isFestiveSeason(DateTime(2027, 6, 1)), isFalse);
  });
}
