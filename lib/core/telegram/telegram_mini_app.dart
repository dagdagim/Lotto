import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'telegram_mini_app_stub.dart'
    if (dart.library.js_interop) 'telegram_mini_app_web.dart'
    as impl;

/// The Telegram Mini App the web app may be running inside.
///
/// web/index.html loads Telegram's script only when Telegram launched the
/// page, so outside Telegram (and in the Android app) [isActive] is false and
/// every call does nothing.
abstract class TelegramMiniApp {
  static final TelegramMiniApp instance = impl.create();

  /// Running inside Telegram, with launch data to sign in with.
  bool get isActive;

  /// Telegram's signed launch data (`Telegram.WebApp.initData`); empty outside.
  String get initData;

  /// Waits for Telegram's script, then tells Telegram the app is ready and
  /// takes the full height. Call once before runApp.
  Future<void> init();

  /// Shows Telegram's own back button, calling [onTap] when pressed; null hides it.
  void setBackButton(void Function()? onTap);

  /// Opens a link in the phone's browser instead of inside Telegram.
  void openExternalLink(String url);
}

/// The Telegram Mini App bridge; tests override it with a fake.
final telegramMiniAppProvider = Provider<TelegramMiniApp>(
  (ref) => TelegramMiniApp.instance,
);
