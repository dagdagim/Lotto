import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_providers.dart';
import 'core/routing/app_router.dart';
import 'core/telegram/telegram_back_button.dart';
import 'core/telegram/telegram_mini_app.dart';
import 'core/theme/nati_theme.dart';

class NatiLottoApp extends ConsumerWidget {
  const NatiLottoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Geez Bid',
      debugShowCheckedModeBanner: false,
      theme: NatiTheme.light(),
      darkTheme: NatiTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => TelegramBackButtonBinder(
        router: router,
        telegram: ref.read(telegramMiniAppProvider),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
