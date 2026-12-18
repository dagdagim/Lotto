import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/models/payment_receipt.dart';

class PaymentHistoryNotifier extends AsyncNotifier<List<PaymentReceipt>> {
  @override
  Future<List<PaymentReceipt>> build() async {
    ref.watch(sessionUserIdProvider);
    return ref.read(profileRepositoryProvider).fetchPaymentHistory();
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(profileRepositoryProvider).fetchPaymentHistory(),
    );
  }
}

final paymentHistoryProvider =
    AsyncNotifierProvider<PaymentHistoryNotifier, List<PaymentReceipt>>(
      PaymentHistoryNotifier.new,
    );
