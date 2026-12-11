import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/models/wallet.dart';

/// The member's Nati Wallet: balance, deposit accounts and history.
class WalletNotifier extends AsyncNotifier<WalletSummary> {
  @override
  Future<WalletSummary> build() {
    // Another member signing in on this device must not see this balance.
    ref.watch(authControllerProvider.select((s) => s.user?.id));
    return ref.read(walletRepositoryProvider).fetchWallet();
  }

  Future<void> refresh() async {
    final next = await AsyncValue.guard(
      () => ref.read(walletRepositoryProvider).fetchWallet(),
    );
    // Keep showing the last balance if a quiet refresh fails.
    if (next.hasError && state.hasValue) return;
    state = next;
  }
}

final walletProvider = AsyncNotifierProvider<WalletNotifier, WalletSummary>(
  WalletNotifier.new,
);
