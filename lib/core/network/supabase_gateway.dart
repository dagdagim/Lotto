import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Safe Supabase gateway for Auth, Storage, and authorized Realtime channels.
///
/// Only initializes when both `NATI_SUPABASE_URL` and `NATI_SUPABASE_ANON_KEY`
/// are supplied at build time. Never embed service-role keys in the app.
class SupabaseGateway {
  SupabaseGateway(this._config);

  final AppConfig _config;
  bool _initialized = false;

  bool get isAvailable => _config.hasSupabase && _initialized;

  Future<void> initializeIfConfigured() async {
    if (!_config.hasSupabase || _initialized) {
      return;
    }
    await Supabase.initialize(
      url: _config.supabaseUrl,
      publishableKey: _config.supabaseAnonKey,
    );
    _initialized = true;
  }

  SupabaseClient? get clientOrNull =>
      isAvailable ? Supabase.instance.client : null;

  /// Subscribes only to authorized auction aggregate status changes and the
  /// authenticated user's own `bid_entries` updates (enforced by RLS).
  RealtimeChannel? subscribeToUserBidUpdates({
    required String userId,
    required void Function(Map<String, dynamic> payload) onUpdate,
  }) {
    final client = clientOrNull;
    if (client == null) return null;

    return client
        .channel('user-bids:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'bid_entries',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) => onUpdate(payload.newRecord),
        )
        .subscribe();
  }
}
