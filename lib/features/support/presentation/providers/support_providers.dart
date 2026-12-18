import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/models/support_models.dart';

final supportFaqsProvider = FutureProvider<List<SupportFaq>>((ref) async {
  return ref.read(supportRepositoryProvider).fetchFaqs();
});

class SupportTicketsNotifier extends AsyncNotifier<List<SupportTicket>> {
  @override
  Future<List<SupportTicket>> build() async {
    ref.watch(sessionUserIdProvider);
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

  /// Sends the member's message on a ticket and puts the updated ticket in place.
  Future<void> reply({required String ticketId, required String body}) async {
    final updated = await ref
        .read(supportRepositoryProvider)
        .reply(ticketId: ticketId, body: body);
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final t in current) t.id == ticketId ? updated : t,
    ]);
  }
}

final supportTicketsProvider =
    AsyncNotifierProvider<SupportTicketsNotifier, List<SupportTicket>>(
      SupportTicketsNotifier.new,
    );
