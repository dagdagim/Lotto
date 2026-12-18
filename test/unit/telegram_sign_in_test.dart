import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/providers/app_providers.dart';
import 'package:nati_lotto/core/telegram/telegram_mini_app.dart';
import 'package:nati_lotto/features/auth/data/auth_repository.dart';
import 'package:nati_lotto/features/auth/domain/models/user_profile.dart';
import 'package:nati_lotto/features/auth/presentation/providers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTelegram implements TelegramMiniApp {
  _FakeTelegram({required this.isActive});
  @override
  final bool isActive;
  @override
  String get initData => isActive ? 'user=%7B%22id%22%3A7%7D&hash=abc' : '';
  @override
  Future<void> init() async {}
  @override
  void setBackButton(void Function()? onTap) {}
  @override
  void openExternalLink(String url) {}
}

/// Records the Telegram calls the controller makes.
class _RecordingAuth extends DemoAuthRepository {
  _RecordingAuth({this.linkedMember});
  final UserProfile? linkedMember;
  final calls = <String>[];

  @override
  Future<UserProfile?> signInWithTelegram(String initData) async {
    calls.add('signIn:$initData');
    return linkedMember;
  }

  @override
  Future<void> linkTelegram(String initData) async => calls.add('link');

  @override
  Future<void> unlinkTelegram() async => calls.add('unlink');
}

const _member = UserProfile(
  id: 'usr_tg',
  fullName: 'Selam Telegram',
  phoneE164: '+251911000111',
  email: null,
  city: 'Addis Ababa',
  phoneVerified: true,
  kycStatus: KycVerificationStatus.verified,
  winnerPublicConsent: false,
);

Future<ProviderContainer> _container(
  _RecordingAuth auth, {
  required bool inTelegram,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(auth),
      telegramMiniAppProvider.overrideWithValue(
        _FakeTelegram(isActive: inTelegram),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a member linked to Telegram is signed in on launch', () async {
    final auth = _RecordingAuth(linkedMember: _member);
    final container = await _container(auth, inTelegram: true);

    await container.read(authControllerProvider.notifier).bootstrap();

    expect(container.read(authControllerProvider).user?.id, 'usr_tg');
    expect(auth.calls.single, startsWith('signIn:'));
  });

  test('an unlinked Telegram account shows the normal sign-in', () async {
    final auth = _RecordingAuth();
    final container = await _container(auth, inTelegram: true);

    await container.read(authControllerProvider.notifier).bootstrap();

    expect(container.read(authControllerProvider).user, isNull);
  });

  test('phone sign-in inside Telegram links the account', () async {
    final auth = _RecordingAuth();
    final container = await _container(auth, inTelegram: true);
    final controller = container.read(authControllerProvider.notifier);
    await controller.bootstrap();

    final ok = await controller.verifyPhoneOtp(
      phoneE164: '+251911000111',
      otpCode: '123456',
    );
    await Future<void>.delayed(Duration.zero);

    expect(ok, isTrue);
    expect(auth.calls, contains('link'));
  });

  test('signing out inside Telegram unlinks the account', () async {
    final auth = _RecordingAuth(linkedMember: _member);
    final container = await _container(auth, inTelegram: true);
    final controller = container.read(authControllerProvider.notifier);
    await controller.bootstrap();

    await controller.signOut();

    expect(auth.calls.last, 'unlink');
    expect(container.read(authControllerProvider).user, isNull);
  });

  test('outside Telegram nothing is linked or unlinked', () async {
    final auth = _RecordingAuth();
    final container = await _container(auth, inTelegram: false);
    final controller = container.read(authControllerProvider.notifier);
    await controller.bootstrap();
    await controller.verifyPhoneOtp(
      phoneE164: '+251911000111',
      otpCode: '123456',
    );
    await controller.signOut();

    expect(auth.calls, isEmpty);
  });
}
