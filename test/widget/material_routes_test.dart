import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nati_lotto/app.dart';
import 'package:nati_lotto/core/routing/app_router.dart';
import 'package:nati_lotto/features/notifications/presentation/screens/notifications_screen.dart';

import 'nati_lotto_flows_test.dart' show buildTestApp;

void main() {
  testWidgets('screens open as Material pages with a transition', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final router = ProviderScope.containerOf(
      tester.element(find.byType(NatiLottoApp)),
    ).read(goRouterProvider);

    router.push('/notifications');
    await tester.pumpAndSettle();

    final route = ModalRoute.of(
      tester.element(find.byType(NotificationsScreen)),
    )!;
    expect(route.settings, isA<MaterialPage<void>>());
    expect(route.transitionDuration, greaterThan(Duration.zero));
  });

  testWidgets('an unknown link shows the page-not-found screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle(const Duration(seconds: 2));
    ProviderScope.containerOf(
      tester.element(find.byType(NatiLottoApp)),
    ).read(goRouterProvider).go('/no-such-page');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Go to Home'));
    await tester.pumpAndSettle();
    expect(find.text('Page not found'), findsNothing);
  });
}
