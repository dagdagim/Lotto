import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_providers.dart';
import 'core/routing/app_router.dart';
import 'core/theme/nati_theme.dart';

class NatiLottoApp extends ConsumerWidget {
  const NatiLottoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Nati Lotto',
      debugShowCheckedModeBanner: false,
      theme: NatiTheme.light(),
      darkTheme: NatiTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
