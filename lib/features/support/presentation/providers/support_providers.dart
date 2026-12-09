import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/models/support_models.dart';

final supportFaqsProvider = FutureProvider<List<SupportFaq>>((ref) async {
  return ref.read(supportRepositoryProvider).fetchFaqs();
});

class SupportTicketsNotifier extends AsyncNotifier<List<SupportTicket>> {
  @override
  Future<List<SupportTicket>> build() async {
    return ref.read(supportRepositoryProvider).fetchMyTickets();
  }

  Future<SupportTicket> submitIssue({
    required SupportIssueCategory category,
    required String subject,
    required String description,
    String? referenceCode,
  }) async {
    final created = await ref
        .read(supportRepositoryProvider)
        .submitIssue(
          category: category,
          subject: subject,
          description: description,
          referenceCode: referenceCode,
        );
    state = await AsyncValue.guard(
      () => ref.read(supportRepositoryProvider).fetchMyTickets(),
    );
    return created;
  }
}

final supportTicketsProvider =
    AsyncNotifierProvider<SupportTicketsNotifier, List<SupportTicket>>(
      SupportTicketsNotifier.new,
    );
