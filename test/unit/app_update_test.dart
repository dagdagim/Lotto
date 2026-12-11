import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/update/app_update.dart';

Map<String, Object?> _manifest({
  Object? build = 5,
  Object? url = 'https://natilotto.pro.et/nati-lotto.apk',
  Object? minBuild,
  Object? notes,
}) => {
  'android': {
    'version': '1.2.0',
    'build': build,
    'url': url,
    'minBuild': ?minBuild,
    'notes': ?notes,
  },
};

void main() {
  group('AppRelease.fromManifest', () {
    test('reads a full manifest', () {
      final release = AppRelease.fromManifest(
        _manifest(minBuild: 3, notes: ['Wallet', 7, 'Faster']),
      );
      expect(release, isNotNull);
      expect(release!.version, '1.2.0');
      expect(release.build, 5);
      expect(release.minBuild, 3);
      expect(release.notes, ['Wallet', 'Faster']); // non-strings dropped
    });

    test('defaults minBuild and notes', () {
      final release = AppRelease.fromManifest(_manifest())!;
      expect(release.minBuild, 0);
      expect(release.notes, isEmpty);
    });

    test('rejects malformed or unsafe manifests', () {
      expect(AppRelease.fromManifest(null), isNull);
      expect(AppRelease.fromManifest('nope'), isNull);
      expect(AppRelease.fromManifest({'ios': {}}), isNull);
      expect(AppRelease.fromManifest(_manifest(build: '5')), isNull);
      expect(
        AppRelease.fromManifest(_manifest(url: 'http://x.et/a.apk')),
        isNull,
      );
      expect(AppRelease.fromManifest(_manifest(url: 42)), isNull);
    });

    test('the shipped web/app-version.json is valid and matches pubspec', () {
      final release = AppRelease.fromManifest(
        jsonDecode(File('web/app-version.json').readAsStringSync()),
      );
      expect(release, isNotNull);
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final version = RegExp(
        r'^version:\s*([\d.]+)\+(\d+)',
        multiLine: true,
      ).firstMatch(pubspec)!;
      expect(release!.version, version.group(1));
      expect(release.build, int.parse(version.group(2)!));
    });
  });

  test('buildNumberOf strips the split-per-ABI offset', () {
    expect(buildNumberOf('2'), 2);
    expect(buildNumberOf('2002'), 2); // arm64-v8a
    expect(buildNumberOf('1003'), 3); // armeabi-v7a
    expect(buildNumberOf('4015'), 15); // x86_64
    expect(buildNumberOf(''), 0);
  });

  group('AppUpdate.check', () {
    final release = AppRelease.fromManifest(_manifest(minBuild: 3))!;

    test('nothing when up to date or ahead', () {
      expect(AppUpdate.check(release, 5), isNull);
      expect(AppUpdate.check(release, 9), isNull);
      expect(AppUpdate.check(null, 1), isNull);
    });

    test('optional when at or above minBuild', () {
      final update = AppUpdate.check(release, 4)!;
      expect(update.isRequired, isFalse);
      expect(AppUpdate.check(release, 3)!.isRequired, isFalse);
    });

    test('required below minBuild', () {
      expect(AppUpdate.check(release, 2)!.isRequired, isTrue);
    });
  });
}
