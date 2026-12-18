import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'telegram_mini_app.dart';

TelegramMiniApp create() => _WebTelegram();

extension type _WebApp(JSObject _) implements JSObject {
  external String get initData;
  external void ready();
  external void expand();
  external void setHeaderColor(String color);
  external void setBackgroundColor(String color);
  external void disableVerticalSwipes();
  external bool isVersionAtLeast(String version);
  external void openLink(String url);
  @JS('BackButton')
  external _BackButton get backButton;
}

extension type _BackButton(JSObject _) implements JSObject {
  external void show();
  external void hide();
  external void onClick(JSFunction callback);
  external void offClick(JSFunction callback);
}

class _WebTelegram implements TelegramMiniApp {
  _WebApp? _app;
  JSFunction? _backHandler;

  /// Set by web/index.html when Telegram launched this page.
  bool get _launchedByTelegram =>
      globalContext.getProperty<JSAny?>('natiInTelegram'.toJS).dartify() ==
      true;

  _WebApp? _lookup() {
    final telegram = globalContext.getProperty<JSObject?>('Telegram'.toJS);
    final app = telegram?.getProperty<JSObject?>('WebApp'.toJS);
    return app == null ? null : _WebApp(app);
  }

  @override
  bool get isActive => _app != null && _app!.initData.isNotEmpty;

  @override
  String get initData => _app?.initData ?? '';

  @override
  Future<void> init() async {
    if (!_launchedByTelegram) return;
    // The script loads asynchronously; give a slow connection a few seconds.
    for (var i = 0; i < 50 && _app == null; i++) {
      _app = _lookup();
      if (_app == null) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    final app = _app;
    if (app == null) return;
    try {
      app.ready();
      app.expand();
      app.setHeaderColor('#17150F');
      app.setBackgroundColor('#F4F1EA');
      // Scrolling a list must not swipe the Mini App closed.
      if (app.isVersionAtLeast('7.7')) app.disableVerticalSwipes();
    } catch (_) {
      // Older Telegram versions lack some calls; the app still works.
    }
  }

  @override
  void setBackButton(void Function()? onTap) {
    final app = _app;
    if (app == null) return;
    try {
      final button = app.backButton;
      if (_backHandler != null) button.offClick(_backHandler!);
      _backHandler = null;
      if (onTap == null) {
        button.hide();
        return;
      }
      _backHandler = onTap.toJS;
      button.onClick(_backHandler!);
      button.show();
    } catch (_) {}
  }

  @override
  void openExternalLink(String url) {
    try {
      _app?.openLink(url);
    } catch (_) {}
  }
}
