import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/features/auth/data/auth_repository.dart';

void main() {
  test(
    'phone OTP uses the entered phone and leaves profile details for the user',
    () async {
      final repository = DemoAuthRepository();
      const phone = '+251911234567';

      await repository.requestPhoneOtp(phone);
      final profile = await repository.verifyPhoneOtp(
        phoneE164: phone,
        otpCode: '123456',
      );

      expect(profile.phoneE164, phone);
      expect(profile.fullName, 'Geez Member');
      expect(profile.email, isNull);
      expect(profile.needsProfileCompletion, isTrue);

      final completed = await repository.updateProfile(
        profile.copyWith(fullName: 'Abebe Kebede'),
      );
      expect(completed.fullName, 'Abebe Kebede');
      expect(completed.email, isNull);
      expect(completed.needsProfileCompletion, isFalse);

      // Accounts created before the rename still carry the old placeholder.
      final legacy = profile.copyWith(fullName: 'Nati Member');
      expect(legacy.needsProfileCompletion, isTrue);
    },
  );
}
