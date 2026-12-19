import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auctions/data/auction_repository.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/bidding/data/bidding_repository.dart';
import '../../features/notifications/data/notifications_repository.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/support/data/support_repository.dart';
import '../../features/wallet/data/wallet_repository.dart';
import '../../features/winners/data/winners_repository.dart';
import '../config/app_config.dart';
import '../../features/auctions/data/api_auction_repository.dart';
import '../../features/auth/data/api_auth_repository.dart';
import '../../features/bidding/data/api_bidding_repository.dart';
import '../../features/bidding/data/pending_payment_store.dart';
import '../network/api_client.dart';
import '../network/api_repositories.dart';
import '../network/token_store.dart';
import '../network/supabase_gateway.dart';
import '../push/push_service.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in ProviderScope.',
  );
});

final themeModeProvider = StateProvider<ThemeMode>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final saved = prefs.getString('nati_theme_mode');
  return switch (saved) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.light,
  };
});

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokens = ref.watch(tokenStoreProvider);
  return ApiClient(config: config, tokenProvider: tokens.load);
});

/// True when the app talks to the real API instead of the demo repositories.
final useRemoteApiProvider = Provider<bool>((ref) {
  final config = ref.watch(appConfigProvider);
  return !config.useDemoData && config.hasRemoteApi;
});

/// Phone push notifications; overridden in main() once Firebase is initialised.
final pushServiceProvider = Provider<PushService>(
  (ref) => PushService.disabled(),
);

final supabaseGatewayProvider = Provider<SupabaseGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  return SupabaseGateway(config);
});

final demoAuctionRepositoryProvider = Provider<DemoAuctionRepository>((ref) {
  return DemoAuctionRepository();
});

final auctionRepositoryProvider = Provider<AuctionRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiAuctionRepository(ref.watch(apiClientProvider));
  }
  return ref.watch(demoAuctionRepositoryProvider);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiAuthRepository(
      ref.watch(apiClientProvider),
      ref.watch(tokenStoreProvider),
    );
  }
  return DemoAuthRepository();
});

final demoNotificationsRepositoryProvider =
    Provider<DemoNotificationsRepository>((ref) {
      return DemoNotificationsRepository();
    });

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiNotificationsRepository(ref.watch(apiClientProvider));
  }
  return ref.watch(demoNotificationsRepositoryProvider);
});

final demoProfileRepositoryProvider = Provider<DemoProfileRepository>((ref) {
  return DemoProfileRepository();
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiProfileRepository(ref.watch(apiClientProvider));
  }
  return ref.watch(demoProfileRepositoryProvider);
});

final pendingPaymentStoreProvider = Provider<PendingPaymentStore>((ref) {
  return PendingPaymentStore(ref.watch(sharedPreferencesProvider));
});

final biddingRepositoryProvider = Provider<BiddingRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiBiddingRepository(
      ref.watch(apiClientProvider),
      pendingPayments: ref.watch(pendingPaymentStoreProvider),
    );
  }
  return DemoBiddingRepository(
    auctionRepository: ref.watch(demoAuctionRepositoryProvider),
    notificationsRepository: ref.watch(demoNotificationsRepositoryProvider),
    profileRepository: ref.watch(demoProfileRepositoryProvider),
  );
});

final winnersRepositoryProvider = Provider<WinnersRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiWinnersRepository(ref.watch(apiClientProvider));
  }
  return DemoWinnersRepository();
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiSupportRepository(ref.watch(apiClientProvider));
  }
  return DemoSupportRepository();
});

final demoWalletRepositoryProvider = Provider<DemoWalletRepository>((ref) {
  return DemoWalletRepository();
});

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  if (ref.watch(useRemoteApiProvider)) {
    return ApiWalletRepository(ref.watch(apiClientProvider));
  }
  return ref.watch(demoWalletRepositoryProvider);
});
