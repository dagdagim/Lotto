import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../../core/utils/bid_amount.dart';
import '../../../auctions/domain/models/auction.dart';
import '../../../auctions/presentation/providers/auction_providers.dart';
import '../../../notifications/presentation/providers/notifications_providers.dart';
import '../../../profile/presentation/providers/profile_providers.dart';
import '../../../wallet/data/wallet_repository.dart';
import '../../../wallet/presentation/providers/wallet_providers.dart';
import '../../data/bidding_repository.dart';
import '../../domain/models/bid_entry.dart';
import '../../domain/models/payment_intent.dart';

enum MyBidsFilter {
  all,
  active,
  currentlyUnique,
  duplicate,
  completed;

  String get label => switch (this) {
    MyBidsFilter.all => 'All Bids',
    MyBidsFilter.active => 'Active',
    MyBidsFilter.currentlyUnique => 'Currently Unique',
    MyBidsFilter.duplicate => 'Duplicate',
    MyBidsFilter.completed => 'Completed',
  };
}

class MyBidsNotifier extends AsyncNotifier<List<BidEntry>> {
  @override
  Future<List<BidEntry>> build() async {
    ref.watch(sessionUserIdProvider);
    return ref.read(biddingRepositoryProvider).fetchMyBids();
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(biddingRepositoryProvider).fetchMyBids(),
    );
  }

  Future<BidEntry?> simulateDuplicateAlert(String bidId) async {
    final updated = await ref
        .read(biddingRepositoryProvider)
        .simulateCompetitorDuplicate(bidId);
    await refresh();
    await ref.read(notificationsProvider.notifier).refresh();
    return updated;
  }
}

final myBidsProvider = AsyncNotifierProvider<MyBidsNotifier, List<BidEntry>>(
  MyBidsNotifier.new,
);

final myBidsFilterProvider = StateProvider<MyBidsFilter>((ref) {
  ref.watch(sessionUserIdProvider);
  return MyBidsFilter.all;
});

final filteredMyBidsProvider = Provider<AsyncValue<List<BidEntry>>>((ref) {
  final bidsAsync = ref.watch(myBidsProvider);
  final filter = ref.watch(myBidsFilterProvider);

  return bidsAsync.whenData((bids) {
    return bids.where((bid) {
      return switch (filter) {
        MyBidsFilter.all => true,
        MyBidsFilter.active => bid.status.isActive,
        MyBidsFilter.currentlyUnique => bid.status == BidStatus.currentlyUnique,
        MyBidsFilter.duplicate => bid.status == BidStatus.duplicate,
        MyBidsFilter.completed => !bid.status.isActive,
      };
    }).toList();
  });
});

class CheckoutState extends Equatable {
  const CheckoutState({
    this.phase = PaymentVerificationPhase.idle,
    this.selectedMethod = PaymentProviderMethod.wallet,
    this.idempotencyKey,
    this.requestFingerprint,
    this.result,
    this.failure,
  });

  final PaymentVerificationPhase phase;
  final PaymentProviderMethod selectedMethod;
  final String? idempotencyKey;
  final String? requestFingerprint;
  final BidBatchSubmissionResult? result;
  final AppFailure? failure;

  bool get isProcessing =>
      phase == PaymentVerificationPhase.creatingIntent ||
      phase == PaymentVerificationPhase.awaitingProviderConfirmation ||
      phase == PaymentVerificationPhase.verifyingServer ||
      phase == PaymentVerificationPhase.reconciling;

  CheckoutState copyWith({
    PaymentVerificationPhase? phase,
    PaymentProviderMethod? selectedMethod,
    String? idempotencyKey,
    String? requestFingerprint,
    BidBatchSubmissionResult? result,
    bool clearResult = false,
    AppFailure? failure,
    bool clearFailure = false,
  }) {
    return CheckoutState(
      phase: phase ?? this.phase,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      requestFingerprint: requestFingerprint ?? this.requestFingerprint,
      result: clearResult ? null : (result ?? this.result),
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
    phase,
    selectedMethod,
    idempotencyKey,
    requestFingerprint,
    result,
    failure,
  ];
}

class CheckoutController extends AutoDisposeNotifier<CheckoutState> {
  @override
  CheckoutState build() => const CheckoutState();

  void selectMethod(PaymentProviderMethod method) {
    if (state.isProcessing) return;
    if (state.selectedMethod != method) {
      state = CheckoutState(selectedMethod: method);
    }
  }

  void resetFlow() {
    state = CheckoutState(selectedMethod: state.selectedMethod);
  }

  Future<BidBatchSubmissionResult?> payAndSubmitBids({
    required Auction auction,
    required List<BidAmount> amounts,
    SimulatedPaymentOutcome demoOutcome = SimulatedPaymentOutcome.normalSuccess,
  }) async {
    if (state.isProcessing) return null;

    final fingerprint =
        '${auction.id}:${amounts.map((amount) => amount.minorUnits).join(',')}';
    final retainedKey = state.requestFingerprint == fingerprint
        ? state.idempotencyKey
        : null;
    final key =
        retainedKey ??
        'idem_${auction.id}_${amounts.map((amount) => amount.minorUnits).join('_')}_${DateTime.now().microsecondsSinceEpoch}';

    state = state.copyWith(
      idempotencyKey: key,
      requestFingerprint: fingerprint,
      phase: PaymentVerificationPhase.creatingIntent,
      clearFailure: true,
      clearResult: true,
    );

    try {
      final outcome = await ref
          .read(biddingRepositoryProvider)
          .submitVerifiedBids(
            auction: auction,
            amounts: amounts,
            paymentMethod: state.selectedMethod,
            idempotencyKey: key,
            demoOutcome: demoOutcome,
            onPhaseChanged: (phase) {
              state = state.copyWith(phase: phase);
            },
          );

      final wallet = ref.read(walletRepositoryProvider);
      if (state.selectedMethod == PaymentProviderMethod.wallet &&
          wallet is DemoWalletRepository) {
        wallet.spend(outcome.totalPaidEtb.toDouble());
      }
      await _refreshAfterPayment();

      state = state.copyWith(
        phase: PaymentVerificationPhase.accepted,
        result: outcome,
        clearFailure: true,
      );
      return outcome;
    } on AppFailure catch (e) {
      state = state.copyWith(
        phase: PaymentVerificationPhase.failed,
        failure: e,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        phase: PaymentVerificationPhase.failed,
        failure: const UnexpectedFailure(),
      );
      return null;
    }
  }

  /// Picks a hosted payment back up after the app was closed while the
  /// member was on the payment page.
  Future<BidBatchSubmissionResult?> resumePayment(String intentId) async {
    if (state.isProcessing) return null;
    state = state.copyWith(
      phase: PaymentVerificationPhase.awaitingProviderConfirmation,
      clearFailure: true,
      clearResult: true,
    );
    try {
      final outcome = await ref
          .read(biddingRepositoryProvider)
          .resumeHostedPayment(
            intentId,
            onPhaseChanged: (phase) => state = state.copyWith(phase: phase),
          );
      await _refreshAfterPayment();
      state = state.copyWith(
        phase: PaymentVerificationPhase.accepted,
        result: outcome,
        clearFailure: true,
      );
      return outcome;
    } on AppFailure catch (e) {
      state = state.copyWith(
        phase: PaymentVerificationPhase.failed,
        failure: e,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        phase: PaymentVerificationPhase.failed,
        failure: const UnexpectedFailure(),
      );
      return null;
    }
  }

  Future<void> _refreshAfterPayment() => Future.wait([
    ref.read(myBidsProvider.notifier).refresh(),
    ref.read(auctionsProvider.notifier).refresh(),
    ref.read(notificationsProvider.notifier).refresh(),
    ref.read(paymentHistoryProvider.notifier).refresh(),
    ref.read(walletProvider.notifier).refresh(),
  ]);
}

final checkoutControllerProvider =
    AutoDisposeNotifierProvider<CheckoutController, CheckoutState>(
      CheckoutController.new,
    );
