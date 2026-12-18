import '../../../core/errors/app_failure.dart';
import '../../../core/utils/etb_formatter.dart';
import '../domain/models/user_profile.dart';

abstract interface class AuthRepository {
  Future<UserProfile?> restoreSession();
  Future<void> requestPhoneOtp(String phoneE164);
  Future<UserProfile> verifyPhoneOtp({
    required String phoneE164,
    required String otpCode,
  });
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });
  Future<UserProfile> registerAccount({
    required String fullName,
    required String phoneE164,
    required String email,
    required String password,
  });
  Future<UserProfile> signInWithGoogle();

  /// Signs in the member linked to this Telegram account (Mini App only);
  /// null when none is linked yet or Telegram sign-in is unavailable.
  Future<UserProfile?> signInWithTelegram(String initData);

  /// Lets this Telegram account sign the current member in next time.
  Future<void> linkTelegram(String initData);

  /// Stops Telegram from signing the current member in.
  Future<void> unlinkTelegram();

  /// Saves name, city, consent and notification preferences.
  Future<UserProfile> updateProfile(UserProfile profile);
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

class DemoAuthRepository implements AuthRepository {
  UserProfile? _currentUser = const UserProfile(
    id: 'usr_demo_dawit',
    fullName: 'Dawit Tadesse',
    phoneE164: '+251911245678',
    email: 'dawit.tadesse@example.et',
    city: 'Addis Ababa',
    phoneVerified: true,
    kycStatus: KycVerificationStatus.verified,
    winnerPublicConsent: true,
  );

  @override
  Future<UserProfile?> restoreSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return _currentUser;
  }

  @override
  Future<void> requestPhoneOtp(String phoneE164) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final normalized = EtbFormatter.normalizeEthiopianPhone(phoneE164);
    if (normalized == null) {
      throw const ValidationFailure(
        message: 'Enter a valid Ethiopian mobile number (+251 9X or +251 7X).',
      );
    }
  }

  @override
  Future<UserProfile> verifyPhoneOtp({
    required String phoneE164,
    required String otpCode,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (otpCode.trim() == '000000') {
      throw const AuthFailure(
        message: 'Incorrect verification code.',
        recoveryHint:
            'Enter any 6 digits in demo mode (except 000000) to test.',
      );
    }
    final normalized =
        EtbFormatter.normalizeEthiopianPhone(phoneE164) ?? phoneE164;
    _currentUser = UserProfile(
      id: 'usr_phone_${normalized.substring(4)}',
      fullName: 'Nati Member',
      phoneE164: normalized,
      email: null,
      city: 'Addis Ababa',
      phoneVerified: true,
      kycStatus: KycVerificationStatus.verified,
      winnerPublicConsent: true,
    );
    return _currentUser!;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (password.length < 8) {
      throw const AuthFailure(
        message: 'Invalid email or password.',
        recoveryHint: 'Passwords must be at least 8 characters.',
      );
    }
    _currentUser = UserProfile(
      id: 'usr_email_demo',
      fullName: 'Dawit Tadesse',
      phoneE164: '+251911245678',
      email: email.trim(),
      city: 'Addis Ababa',
      phoneVerified: true,
      kycStatus: KycVerificationStatus.verified,
      winnerPublicConsent: true,
    );
    return _currentUser!;
  }

  @override
  Future<UserProfile> registerAccount({
    required String fullName,
    required String phoneE164,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    _currentUser = UserProfile(
      id: 'usr_reg_${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName.trim(),
      phoneE164: EtbFormatter.normalizeEthiopianPhone(phoneE164) ?? phoneE164,
      email: email.trim(),
      city: 'Addis Ababa',
      phoneVerified: false,
      kycStatus: KycVerificationStatus.unverified,
    );
    return _currentUser!;
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    _currentUser = const UserProfile(
      id: 'usr_google_demo',
      fullName: 'Hanna Tesfaye',
      phoneE164: '+251912987654',
      email: 'hanna.tesfaye@gmail.com',
      city: 'Addis Ababa',
      phoneVerified: true,
      kycStatus: KycVerificationStatus.verified,
      winnerPublicConsent: true,
    );
    return _currentUser!;
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    _currentUser = profile;
    return profile;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  @override
  Future<UserProfile?> signInWithTelegram(String initData) async => null;

  @override
  Future<void> linkTelegram(String initData) async {}

  @override
  Future<void> unlinkTelegram() async {}

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 160));
    _currentUser = null;
  }

  @override
  Future<void> deleteAccount() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _currentUser = null;
  }
}
