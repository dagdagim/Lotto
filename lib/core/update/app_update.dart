import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_providers.dart';
import '../theme/nati_colors.dart';
import '../theme/nati_spacing.dart';
import '../widgets/nati_bottom_sheet.dart';
import '../widgets/nati_button.dart';

/// The newest Android build, published next to the APK on the website
/// (web/app-version.json). Both go out in the same deploy, so the notice
/// never points at an older file.
const kUpdateManifestUrl = String.fromEnvironment(
  'NATI_UPDATE_URL',
  // The Vercel address, not natilotto.pro.et: it stays up when the custom
  // domain's DNS does not.
  defaultValue: 'https://nati-lotto.vercel.app/app-version.json',
);

const _snoozeKey = 'nati_update_snoozed';
const _snoozeFor = Duration(hours: 24);

class AppRelease extends Equatable {
  const AppRelease({
    required this.version,
    required this.build,
    required this.url,
    this.minBuild = 0,
    this.notes = const [],
  });

  final String version;
  final int build;
  final String url;

  /// Builds below this one must update before they can be used.
  final int minBuild;
  final List<String> notes;

  /// `{"android": {"version", "build", "url", "minBuild", "notes"}}`
  static AppRelease? fromManifest(Object? json) {
    if (json is! Map) return null;
    final android = json['android'];
    if (android is! Map) return null;
    final build = android['build'];
    final url = android['url'];
    final version = android['version'];
    if (build is! int || url is! String || version is! String) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    return AppRelease(
      version: version,
      build: build,
      url: url,
      minBuild: android['minBuild'] is int ? android['minBuild'] as int : 0,
      notes: (android['notes'] is List)
          ? (android['notes'] as List).whereType<String>().toList()
          : const [],
    );
  }

  @override
  List<Object?> get props => [version, build, url, minBuild, notes];
}

/// An update this install should offer.
class AppUpdate extends Equatable {
  const AppUpdate({required this.release, required this.currentBuild});

  final AppRelease release;
  final int currentBuild;

  bool get isRequired => currentBuild < release.minBuild;

  /// The update for [currentBuild], if [release] is newer.
  static AppUpdate? check(AppRelease? release, int currentBuild) {
    if (release == null || release.build <= currentBuild) return null;
    return AppUpdate(release: release, currentBuild: currentBuild);
  }

  @override
  List<Object?> get props => [release, currentBuild];
}

/// The pubspec build number of an install. Split-per-ABI APKs report
/// `abi * 1000 + build` as their version code (arm64: 2002 for build 2).
int buildNumberOf(String versionCode) {
  final code = int.tryParse(versionCode) ?? 0;
  return code >= 1000 ? code % 1000 : code;
}

/// This install's version, e.g. "1.0.1 (2)".
final installedVersionProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// Only installed Android apps update from the APK; the website is always current.
final updatesSupportedProvider = Provider<bool>(
  (ref) =>
      kReleaseMode &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android,
);

final releaseManifestLoaderProvider = Provider<Future<Object?> Function()>((
  ref,
) {
  return () async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    final res = await dio.get<Object?>(
      kUpdateManifestUrl,
      // Never a cached answer: a new release must show up at once.
      queryParameters: {'t': DateTime.now().millisecondsSinceEpoch},
    );
    return res.data;
  };
});

/// The update to offer, or null (up to date, offline, or not an installed app).
final availableUpdateProvider = FutureProvider<AppUpdate?>((ref) async {
  if (!ref.watch(updatesSupportedProvider)) return null;
  try {
    final info = await ref.watch(installedVersionProvider.future);
    final manifest = await ref.read(releaseManifestLoaderProvider)();
    return AppUpdate.check(
      AppRelease.fromManifest(manifest),
      buildNumberOf(info.buildNumber),
    );
  } catch (_) {
    return null; // Offline or the file is missing: try again next launch.
  }
});

Future<void> openUpdateDownload(AppRelease release) =>
    launchUrl(Uri.parse(release.url), mode: LaunchMode.externalApplication);

/// Wraps the signed-in area: once per launch, offers a newer version.
/// "Later" hides an optional update for a day; a required one can't be skipped.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final update = await ref.read(availableUpdateProvider.future);
    if (update == null || _shown || !mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (!update.isRequired) {
      final snoozed = prefs.getString(_snoozeKey)?.split('@');
      if (snoozed != null &&
          snoozed.length == 2 &&
          snoozed[0] == '${update.release.build}' &&
          DateTime.now().millisecondsSinceEpoch -
                  (int.tryParse(snoozed[1]) ?? 0) <
              _snoozeFor.inMilliseconds) {
        return;
      }
    }
    _shown = true;
    if (update.isRequired) {
      await showRequiredUpdateDialog(context, update.release);
    } else {
      final later = await showUpdateSheet(context, update.release) != true;
      if (later) {
        await prefs.setString(
          _snoozeKey,
          '${update.release.build}@${DateTime.now().millisecondsSinceEpoch}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// True when the member chose to download it.
Future<bool?> showUpdateSheet(BuildContext context, AppRelease release) {
  return showNatiBottomSheet<bool>(
    context: context,
    title: 'Update available',
    subtitle: 'Nati Lotto ${release.version} is ready to download.',
    builder: (sheetContext) => _UpdateBody(
      release: release,
      onUpdate: () {
        openUpdateDownload(release);
        Navigator.of(sheetContext).pop(true);
      },
      onLater: () => Navigator.of(sheetContext).pop(false),
    ),
  );
}

/// Blocks the app until the member downloads the required version.
Future<void> showRequiredUpdateDialog(
  BuildContext context,
  AppRelease release,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AlertDialog(
        icon: const Icon(LucideIcons.download),
        title: const Text('Please update Nati Lotto'),
        content: _UpdateBody(
          release: release,
          lead:
              'This version is no longer supported. Download '
              '${release.version} to keep playing.',
          onUpdate: () => openUpdateDownload(release),
        ),
      ),
    ),
  );
}

class _UpdateBody extends StatelessWidget {
  const _UpdateBody({
    required this.release,
    required this.onUpdate,
    this.onLater,
    this.lead,
  });

  final AppRelease release;
  final VoidCallback onUpdate;
  final VoidCallback? onLater;
  final String? lead;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.natiColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lead != null) ...[
          Text(lead!, style: textTheme.bodyLarge),
          const SizedBox(height: NatiSpacing.sm),
        ],
        if (release.notes.isNotEmpty) ...[
          Text("What's new", style: textTheme.titleSmall),
          const SizedBox(height: NatiSpacing.xxs),
          for (final note in release.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(
                      LucideIcons.sparkles,
                      size: 15,
                      color: colors.accentText,
                    ),
                  ),
                  const SizedBox(width: NatiSpacing.xs),
                  Expanded(child: Text(note, style: textTheme.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: NatiSpacing.xs),
        ],
        Text(
          'Your games, tickets and wallet stay as they are. After the download, '
          'open the file and tap Update.',
          style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: NatiSpacing.md),
        NatiButton(
          label: 'Download update',
          icon: LucideIcons.download,
          onPressed: onUpdate,
        ),
        if (onLater != null) ...[
          const SizedBox(height: NatiSpacing.xs),
          NatiButton(
            label: 'Later',
            variant: NatiButtonVariant.ghost,
            onPressed: onLater,
          ),
        ],
      ],
    );
  }
}

/// Profile row: the installed version, and a download link when a newer one exists.
class AppVersionTile extends ConsumerWidget {
  const AppVersionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.natiColors;
    final textTheme = Theme.of(context).textTheme;
    final info = ref.watch(installedVersionProvider).valueOrNull;
    final update = ref.watch(availableUpdateProvider).valueOrNull;
    final installed = info == null
        ? 'Nati Lotto'
        : 'Nati Lotto ${info.version} (${buildNumberOf(info.buildNumber)})';

    return ListTile(
      minVerticalPadding: 14,
      leading: Icon(
        update == null ? LucideIcons.badgeCheck : LucideIcons.download,
        size: 20,
        color: colors.accentText,
      ),
      title: Text(
        update == null ? 'App version' : 'Update available',
        style: textTheme.titleMedium,
      ),
      subtitle: Text(
        update == null
            ? installed
            : '$installed → ${update.release.version}. Tap to download.',
        style: textTheme.bodyMedium,
      ),
      onTap: update == null
          ? null
          : () => showUpdateSheet(context, update.release),
    );
  }
}
