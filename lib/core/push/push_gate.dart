import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/notifications/presentation/providers/notifications_providers.dart';
import '../providers/app_providers.dart';
import '../theme/nati_spacing.dart';
import '../widgets/nati_bottom_sheet.dart';
import '../widgets/nati_button.dart';
import 'push_service.dart';

const _askedKey = 'nati_push_permission_asked';

/// Wraps the signed-in area: asks once for permission to send notifications
/// (our own explanation first, then the system dialog), registers the phone
/// with the API, refreshes the inbox when a push arrives, and opens the right
/// screen when a notification is tapped.
class PushGate extends ConsumerStatefulWidget {
  const PushGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushGate> createState() => _PushGateState();
}

class _PushGateState extends ConsumerState<PushGate> {
  final _subscriptions = <StreamSubscription<void>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _start() async {
    final push = ref.read(pushServiceProvider);
    if (!push.isSupported ||
        !ref.read(authControllerProvider).isAuthenticated) {
      return;
    }
    _subscriptions
      ..add(push.taps.listen(_open))
      ..add(
        push.received.listen(
          (_) => ref.read(notificationsProvider.notifier).refresh(),
        ),
      );
    final launchTap = push.takePendingTap();
    if (launchTap != null) _open(launchTap);

    var permission = await push.permission();
    final prefs = ref.read(sharedPreferencesProvider);
    if (permission == PushPermission.notDetermined &&
        !(prefs.getBool(_askedKey) ?? false) &&
        mounted) {
      await prefs.setBool(_askedKey, true);
      if (!mounted) return;
      final allow = await showPushPermissionSheet(context);
      if (allow == true) permission = await push.requestPermission();
    }
    if (permission == PushPermission.granted) {
      await push.attach(ref.read(apiClientProvider));
    }
  }

  void _open(PushTarget target) {
    if (!mounted) return;
    ref.read(notificationsProvider.notifier).refresh();
    context.push(target.route);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Our explanation before the system permission dialog. True = "Allow".
Future<bool?> showPushPermissionSheet(BuildContext context) {
  return showNatiBottomSheet<bool>(
    context: context,
    title: 'Turn on notifications',
    subtitle: 'Get a pop-up on your phone when it matters.',
    builder: (sheetContext) {
      final textTheme = Theme.of(sheetContext).textTheme;
      Widget reason(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: NatiSpacing.sm),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: NatiSpacing.sm),
            Expanded(child: Text(text, style: textTheme.bodyLarge)),
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          reason(
            LucideIcons.trophy,
            'Results the moment a lot you joined closes',
          ),
          reason(LucideIcons.alarmClock, 'Reminders before a lot closes'),
          reason(LucideIcons.megaphone, 'News and new lots from Geez Bid'),
          const SizedBox(height: NatiSpacing.md),
          NatiButton(
            label: 'Allow notifications',
            icon: LucideIcons.bellRing,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          const SizedBox(height: NatiSpacing.xs),
          NatiButton(
            label: 'Not now',
            variant: NatiButtonVariant.ghost,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      );
    },
  );
}

/// Profile row: shows whether phone notifications are on and turns them on.
class PushPermissionTile extends ConsumerStatefulWidget {
  const PushPermissionTile({super.key});

  @override
  ConsumerState<PushPermissionTile> createState() => _PushPermissionTileState();
}

class _PushPermissionTileState extends ConsumerState<PushPermissionTile>
    with WidgetsBindingObserver {
  PushPermission? _permission;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the phone's Settings app may have changed the permission.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final permission = await ref.read(pushServiceProvider).permission();
    if (mounted) setState(() => _permission = permission);
  }

  Future<void> _turnOn() async {
    final push = ref.read(pushServiceProvider);
    final permission = await push.requestPermission();
    if (permission == PushPermission.granted) {
      await push.attach(ref.read(apiClientProvider));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Notifications are blocked. Turn them on in your phone\'s '
            'Settings → Apps → Geez Bid → Notifications.',
          ),
        ),
      );
    }
    if (mounted) setState(() => _permission = permission);
  }

  @override
  Widget build(BuildContext context) {
    final permission = _permission;
    if (permission == null || permission == PushPermission.unsupported) {
      return const SizedBox.shrink();
    }
    final on = permission == PushPermission.granted;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 14,
      leading: Icon(on ? LucideIcons.bellRing : LucideIcons.bellOff, size: 20),
      title: const Text('Phone notifications'),
      subtitle: Text(
        on
            ? 'On: alerts pop up on this phone'
            : 'Off: tap to get alerts on this phone',
      ),
      trailing: on ? null : const Icon(LucideIcons.chevronRight, size: 18),
      onTap: on ? null : _turnOn,
    );
  }
}
