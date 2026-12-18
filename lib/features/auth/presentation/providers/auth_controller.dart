import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/telegram/telegram_mini_app.dart';
import '../../data/auth_repository.dart';
import '../../domain/models/user_profile.dart';

class AuthState extends Equatable {
  const AuthState({
    this.isInitialized = false,
    this.hasCompletedOnboarding = false,
    this.user,
    this.pendingPhoneE164,
    this.isBusy = false,
    this.failure,
  });

  final bool isInitialized;
  final bool hasCompletedOnboarding;
  final UserProfile? user;
  final String? pendingPhoneE164;
  final bool isBusy;
  final AppFailure? failure;

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    bool? isInitialized,
    bool? hasCompletedOnboarding,
    UserProfile? user,
    bool clearUser = false,
    String? pendingPhoneE164,
    bool clearPendingPhone = false,
    bool? isBusy,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return AuthState(
      isInitialized: isInitialized ?? this.isInitialized,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      user: clearUser ? null : (user ?? this.user),
      pendingPhoneE164: clearPendingPhone
          ? null
          : (pendingPhoneE164 ?? this.pendingPhoneE164),
      isBusy: isBusy ?? this.isBusy,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
    isInitialized,
    hasCompletedOnboarding,
    user,
    pendingPhoneE164,
    isBusy,
    failure,
  ];
}

class AuthController extends Notifier<AuthState> {
  static const _onboardingKey = 'nati_onboarding_completed';
  static const _demoSignedInKey = 'nati_demo_signed_in';

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final onboarded = prefs.getBool(_onboardingKey) ?? false;
    return AuthState(hasCompletedOnboarding: onboarded);
  }

  Future<void> bootstrap() async {
    if (state.isInitialized) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final onboarded = prefs.getBool(_onboardingKey) ?? false;
    final wasSignedIn = prefs.getBool(_demoSignedInKey) ?? false;

    UserProfile? restored;
    if (wasSignedIn) {
      restored = await _repo.restoreSession();
    }
    // In the Telegram Mini App, a member who linked Telegram earlier is
    // signed in from Telegram's signed launch data, with no SMS code.
    final telegram = ref.read(telegramMiniAppProvider);
    if (restored == null && telegram.isActive) {
      restored = await _repo.signInWithTelegram(telegram.initData);
      if (restored != null) {
        await prefs.setBool(_demoSignedInKey, true);
        await prefs.setBool(_onboardingKey, true);
      }
    }

    state = state.copyWith(
      isInitialized: true,
      hasCompletedOnboarding: onboarded,
      user: restored,
      clearUser: restored == null,
      clearFailure: true,
    );
  }

  Future<void> completeOnboarding() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_onboardingKey, true);
    state = state.copyWith(hasCompletedOnboarding: true);
  }

  Future<bool> requestPhoneOtp(String phoneE164) async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      await _repo.requestPhoneOtp(phoneE164);
      state = state.copyWith(isBusy: false, pendingPhoneE164: phoneE164);
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  Future<bool> verifyPhoneOtp({
    required String phoneE164,
    required String otpCode,
  }) async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final profile = await _repo.verifyPhoneOtp(
        phoneE164: phoneE164,
        otpCode: otpCode,
      );
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool(_demoSignedInKey, true);
      await prefs.setBool(_onboardingKey, true);
      state = state.copyWith(
        isBusy: false,
        hasCompletedOnboarding: true,
        user: profile,
        clearPendingPhone: true,
      );
      _linkTelegram();
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final profile = await _repo.signInWithEmail(
        email: email,
        password: password,
      );
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool(_demoSignedInKey, true);
      await prefs.setBool(_onboardingKey, true);
      state = state.copyWith(
        isBusy: false,
        hasCompletedOnboarding: true,
        user: profile,
      );
      _linkTelegram();
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  Future<bool> registerAccount({
    required String fullName,
    required String phoneE164,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final profile = await _repo.registerAccount(
        fullName: fullName,
        phoneE164: phoneE164,
        email: email,
        password: password,
      );
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool(_demoSignedInKey, true);
      await prefs.setBool(_onboardingKey, true);
      state = state.copyWith(
        isBusy: false,
        hasCompletedOnboarding: true,
        user: profile,
      );
      _linkTelegram();
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final profile = await _repo.signInWithGoogle();
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool(_demoSignedInKey, true);
      await prefs.setBool(_onboardingKey, true);
      state = state.copyWith(
        isBusy: false,
        hasCompletedOnboarding: true,
        user: profile,
      );
      _linkTelegram();
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      await _repo.sendPasswordReset(email);
      state = state.copyWith(isBusy: false);
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isBusy: false, failure: e);
      return false;
    } catch (_) {
      state = state.copyWith(isBusy: false, failure: const UnexpectedFailure());
      return false;
    }
  }

  /// Applies the change at once, then saves it; reverts if saving fails.
  Future<bool> updateProfile(UserProfile updated) async {
    final previous = state.user;
    state = state.copyWith(user: updated, clearFailure: true);
    try {
      final saved = await _repo.updateProfile(updated);
      state = state.copyWith(user: saved);
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(user: previous, failure: e);
      return false;
    }
  }

  void clearError() {
    state = state.copyWith(clearFailure: true);
  }

  /// Inside Telegram, remembers this member for the Telegram account so the
  /// Mini App signs them in next time. Best effort: sign-in already worked.
  void _linkTelegram() {
    final telegram = ref.read(telegramMiniAppProvider);
    if (!telegram.isActive) return;
    _repo.linkTelegram(telegram.initData).catchError((Object _) {});
  }

  /// Stops pushes to this phone while the session token still works.
  Future<void> _detachPush() =>
      ref.read(pushServiceProvider).detach(ref.read(apiClientProvider));

  Future<void> signOut() async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    await _detachPush();
    // Signing out in Telegram must stop Telegram from signing back in.
    if (ref.read(telegramMiniAppProvider).isActive) {
      try {
        await _repo.unlinkTelegram();
      } catch (_) {}
    }
    await _repo.signOut();
    // A payment the previous member left unfinished is theirs, not the next one's.
    await ref.read(pendingPaymentStoreProvider).clear();
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_demoSignedInKey, false);
    state = state.copyWith(isBusy: false, clearUser: true);
  }

  Future<void> deleteAccount() async {
    state = state.copyWith(isBusy: true, clearFailure: true);
    await _detachPush();
    await _repo.deleteAccount();
    await ref.read(pendingPaymentStoreProvider).clear();
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(_demoSignedInKey, false);
    state = state.copyWith(isBusy: false, clearUser: true);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// The signed-in member's id, or null. Providers that hold one member's data
/// watch it, so they reload when someone else signs in on the same phone and
/// never show the previous member's bids, tickets or messages.
final sessionUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((s) => s.user?.id)),
);
