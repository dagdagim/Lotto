import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A hosted payment (Chapa) the member left the app to finish.
class PendingPayment {
  const PendingPayment({required this.intentId, required this.auctionId});

  final String intentId;
  final String auctionId;
}

/// Remembers the payment in progress while the member is on the provider's
/// page, so the app can pick it back up if Android closed it in the meantime.
class PendingPaymentStore {
  PendingPaymentStore(this._prefs);

  static const _key = 'nati_pending_payment';

  /// Matches how long the server holds the numbers of an unfinished checkout.
  static const maxAge = Duration(minutes: 30);

  final SharedPreferences _prefs;

  Future<void> save(PendingPayment payment) => _prefs.setString(
    _key,
    jsonEncode({
      'intentId': payment.intentId,
      'auctionId': payment.auctionId,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
    }),
  );

  PendingPayment? read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.parse(j['savedAt'] as String);
      if (DateTime.now().toUtc().difference(savedAt) > maxAge) {
        clear();
        return null;
      }
      return PendingPayment(
        intentId: j['intentId'] as String,
        auctionId: j['auctionId'] as String,
      );
    } catch (_) {
      clear();
      return null;
    }
  }

  Future<void> clear() => _prefs.remove(_key);
}
