import 'package:flutter/foundation.dart';

/// Environment configuration loaded strictly from compile-time `--dart-define`
/// flags. Never place private backend credentials, service-role keys, or
/// payment gateway secrets in client code.
@immutable
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.useDemoData,
    required this.environmentName,
  });

  final String apiBaseUrl;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool useDemoData;
  final String environmentName;

  bool get hasRemoteApi => apiBaseUrl.trim().isNotEmpty;

  bool get hasSupabase =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Talks to the Nati Lotto API by default.
  ///
  /// * `NATI_API_BASE_URL` points at a specific server (required for release
  ///   builds and for a physical phone, e.g. `http://192.168.1.20:4100/v1`).
  /// * Without it, debug and profile builds use the API on this computer:
  ///   `10.0.2.2` from the Android emulator, `localhost` everywhere else.
  /// * `NATI_DEMO_MODE=true` runs on the built-in demo data with no server.
  factory AppConfig.fromEnvironment() {
    const definedApiUrl = String.fromEnvironment('NATI_API_BASE_URL');
    const supabaseUrl = String.fromEnvironment('NATI_SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('NATI_SUPABASE_ANON_KEY');
    const envName = String.fromEnvironment(
      'NATI_ENV',
      defaultValue: 'development',
    );
    const forceDemo = bool.fromEnvironment('NATI_DEMO_MODE');

    final apiBaseUrl = definedApiUrl.trim().isNotEmpty
        ? definedApiUrl.trim()
        : (kReleaseMode ? '' : localDevApiUrl());

    return AppConfig(
      apiBaseUrl: apiBaseUrl,
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      useDemoData: forceDemo || apiBaseUrl.isEmpty,
      environmentName: envName,
    );
  }

  /// The API started with `npm run start:dev` in /backend (port 4100).
  static String localDevApiUrl() {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? 'http://10.0.2.2:4100/v1' : 'http://localhost:4100/v1';
  }
}
