import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_errors.dart';
import '../../../core/network/token_store.dart';
import '../../../core/utils/etb_formatter.dart';
import '../domain/models/user_profile.dart';
import 'auth_repository.dart';

/// Sign-in against the Nati Lotto API. The access token lives in [TokenStore].
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  Future<UserProfile> _session(Map<String, dynamic> body) async {
    await _tokens.save(body['accessToken'] as String);
    return userFromJson(body['user'] as Map<String, dynamic>);
  }

  String _phone(String raw) {
    final phone = EtbFormatter.normalizeEthiopianPhone(raw);
    if (phone == null) {
      throw const ValidationFailure(
        message: 'Enter a valid Ethiopian mobile number (+251 9X or +251 7X).',
      );
    }
    return phone;
  }

  @override
  Future<UserProfile?> restoreSession() async {
    final token = await _tokens.load();
    if (token == null) return null;
    try {
      final res = await _api.get<Map<String, dynamic>>('/users/me');
      return userFromJson(res.data!);
    } catch (error) {
      final failure = mapApiError(error);
      if (failure is AuthFailure) {
        await _tokens.clear();
        return null;
      }
      throw failure;
    }
  }

  @override
  Future<void> requestPhoneOtp(String phoneE164) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/otp/request',
      data: {'phone': _phone(phoneE164)},
    );
    // Sandbox servers return the code so development needs no SMS gateway.
    final devCode = res.data?['devCode'];
    if (devCode != null && kDebugMode) {
      debugPrint('[Nati Lotto] Sandbox OTP for $phoneE164: $devCode');
    }
  });

  @override
  Future<UserProfile> verifyPhoneOtp({
    required String phoneE164,
    required String otpCode,
  }) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/otp/verify',
      data: {'phone': _phone(phoneE164), 'code': otpCode.trim()},
    );
    return _session(res.data!);
  });

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/email/login',
      data: {'email': email.trim(), 'password': password},
    );
    return _session(res.data!);
  });

  @override
  Future<UserProfile> registerAccount({
    required String fullName,
    required String phoneE164,
    required String email,
    required String password,
  }) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/email/register',
      data: {
        'fullName': fullName.trim(),
        'phone': _phone(phoneE164),
        'email': email.trim(),
        'password': password,
      },
    );
    return _session(res.data!);
  });

  @override
  Future<UserProfile> signInWithGoogle() => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>('/auth/google');
    return _session(res.data!);
  });

  @override
  Future<UserProfile?> signInWithTelegram(String initData) async {
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/auth/telegram',
        data: {'initData': initData},
      );
      return await _session(res.data!);
    } catch (_) {
      // Not linked yet, or the launch data expired: sign in the usual way.
      return null;
    }
  }

  @override
  Future<void> linkTelegram(String initData) => guardApi(() async {
    await _api.post<Map<String, dynamic>>(
      '/auth/telegram/link',
      data: {'initData': initData},
    );
  });

  @override
  Future<void> unlinkTelegram() => guardApi(() async {
    await _api.post<Map<String, dynamic>>('/auth/telegram/unlink');
  });

  @override
  Future<void> sendPasswordReset(String email) => guardApi(() async {
    await _api.post<Map<String, dynamic>>(
      '/auth/password/reset',
      data: {'email': email.trim()},
    );
  });

  @override
  Future<UserProfile> updateProfile(UserProfile profile) => guardApi(() async {
    final prefs = profile.notificationPreferences;
    final res = await _api.patch<Map<String, dynamic>>(
      '/users/me',
      data: {
        'fullName': profile.fullName,
        'city': profile.city,
        if (profile.email != null && profile.email!.isNotEmpty)
          'email': profile.email,
        'winnerPublicConsent': profile.winnerPublicConsent,
        'notificationPreferences': {
          'bidStatusAlerts': prefs.bidStatusAlerts,
          'closingSoonAlerts': prefs.closingSoonAlerts,
          'winnerAnnouncements': prefs.winnerAnnouncements,
          'paymentAndDelivery': prefs.paymentAndDelivery,
        },
      },
    );
    return userFromJson(res.data!);
  });

  @override
  Future<void> signOut() => _tokens.clear();

  @override
  Future<void> deleteAccount() => guardApi(() async {
    await _api.delete<void>('/users/me');
    await _tokens.clear();
  });
}

UserProfile userFromJson(Map<String, dynamic> j) {
  final prefs = j['notificationPreferences'] as Map<String, dynamic>? ?? {};
  return UserProfile(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    phoneE164: j['phoneE164'] as String,
    email: j['email'] as String?,
    city: j['city'] as String? ?? 'Addis Ababa',
    phoneVerified: j['phoneVerified'] as bool? ?? false,
    kycStatus:
        KycVerificationStatus.values.asNameMap()[j['kycStatus']] ??
        KycVerificationStatus.unverified,
    winnerPublicConsent: j['winnerPublicConsent'] as bool? ?? false,
    notificationPreferences: NotificationPreferences(
      bidStatusAlerts: prefs['bidStatusAlerts'] as bool? ?? true,
      closingSoonAlerts: prefs['closingSoonAlerts'] as bool? ?? true,
      winnerAnnouncements: prefs['winnerAnnouncements'] as bool? ?? true,
      paymentAndDelivery: prefs['paymentAndDelivery'] as bool? ?? true,
    ),
  );
}
