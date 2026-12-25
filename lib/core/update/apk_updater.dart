import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Downloads a new Geez Bid APK inside the app and hands it to Android's
/// package installer, so members never leave for the browser.
///
/// Native side: `MainActivity.kt` (channel `geezbid/updater`) and the
/// `UpdateFileProvider` declared in AndroidManifest.xml.
abstract class ApkUpdater {
  /// Downloads [url] (release [build]) and returns the saved file's path.
  /// [onProgress] gets bytes received and the total (-1 when unknown).
  Future<String> download({
    required String url,
    required int build,
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  });

  /// Android 8+ asks once per app before it may install APKs.
  Future<bool> canInstall();

  /// Opens the "Install unknown apps" switch for Geez Bid.
  Future<void> openInstallSettings();

  /// Opens the system installer; false if Android could not show it.
  Future<bool> install(String path);
}

class AndroidApkUpdater implements ApkUpdater {
  AndroidApkUpdater({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              // No receive timeout: the APK is ~24 MB over mobile data.
            ),
          );

  static const _channel = MethodChannel('geezbid/updater');
  final Dio _dio;

  @override
  Future<String> download({
    required String url,
    required int build,
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    final dirPath = await _channel.invokeMethod<String>('updateDir');
    if (dirPath == null) throw StateError('No folder for the update.');
    final dir = Directory(dirPath);
    final target = File('${dir.path}/geez-bid-$build.apk');

    // Finished earlier (the member closed the installer): reuse it.
    if (await target.exists() && await target.length() > 0) {
      final size = await target.length();
      onProgress(size, size);
      return target.path;
    }

    // Older downloads and half-finished files only take up space.
    await for (final entity in dir.list()) {
      if (entity is File) await entity.delete();
    }

    final partial = File('${target.path}.part');
    await _dio.download(
      url,
      partial.path,
      cancelToken: cancelToken,
      deleteOnError: true,
      onReceiveProgress: onProgress,
      options: Options(headers: {'Cache-Control': 'no-cache'}),
    );
    // Renamed only once complete, so a cut-off download is never installed.
    await partial.rename(target.path);
    return target.path;
  }

  @override
  Future<bool> canInstall() async =>
      await _channel.invokeMethod<bool>('canInstall') ?? false;

  @override
  Future<void> openInstallSettings() =>
      _channel.invokeMethod<void>('openInstallSettings');

  @override
  Future<bool> install(String path) async =>
      await _channel.invokeMethod<bool>('install', {'path': path}) ?? false;
}

final apkUpdaterProvider = Provider<ApkUpdater>((ref) => AndroidApkUpdater());
