import 'telegram_mini_app.dart';

TelegramMiniApp create() => _NoTelegram();

class _NoTelegram implements TelegramMiniApp {
  @override
  bool get isActive => false;
  @override
  String get initData => '';
  @override
  Future<void> init() async {}
  @override
  void setBackButton(void Function()? onTap) {}
  @override
  void openExternalLink(String url) {}
}
