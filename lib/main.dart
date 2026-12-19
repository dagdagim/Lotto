import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/network/supabase_gateway.dart';
import 'core/providers/app_providers.dart';
import 'core/push/push_service.dart';
import 'core/telegram/telegram_mini_app.dart';
import 'core/theme/nati_typography.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  NatiTypography.configureFontPolicy(allowRuntimeFetching: false);

  final config = AppConfig.fromEnvironment();
  final prefs = await SharedPreferences.getInstance();
  final supabase = SupabaseGateway(config);
  await supabase.initializeIfConfigured();
  final push = await PushService.initialize(config);
  // Inside Telegram, wait for its script before the router reads the address.
  await TelegramMiniApp.instance.init();

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        sharedPreferencesProvider.overrideWithValue(prefs),
        supabaseGatewayProvider.overrideWithValue(supabase),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const NatiLottoApp(),
    ),
  );
}
