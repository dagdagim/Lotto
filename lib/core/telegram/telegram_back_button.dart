import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'telegram_mini_app.dart';

/// Inside the Telegram Mini App, shows Telegram's own back button whenever
/// the app has a page to go back to, and goes back when it is pressed.
class TelegramBackButtonBinder extends StatefulWidget {
  const TelegramBackButtonBinder({
    required this.router,
    required this.telegram,
    required this.child,
    super.key,
  });

  final GoRouter router;
  final TelegramMiniApp telegram;
  final Widget child;

  @override
  State<TelegramBackButtonBinder> createState() =>
      _TelegramBackButtonBinderState();
}

class _TelegramBackButtonBinderState extends State<TelegramBackButtonBinder> {
  bool? _shown;

  @override
  void initState() {
    super.initState();
    if (!widget.telegram.isActive) return;
    widget.router.routerDelegate.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    final canPop = widget.router.canPop();
    if (canPop == _shown) return;
    _shown = canPop;
    widget.telegram.setBackButton(canPop ? _back : null);
  }

  void _back() {
    if (widget.router.canPop()) widget.router.pop();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
