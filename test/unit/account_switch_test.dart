import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/providers/app_providers.dart';
import 'package:nati_lotto/features/auth/presentation/providers/auth_controller.dart';
import 'package:nati_lotto/features/bidding/data/bidding_repository.dart';
import 'package:nati_lotto/features/bidding/domain/models/bid_entry.dart';
import 'package:nati_lotto/features/bidding/presentation/providers/bidding_providers.dart';
import 'package:nati_lotto/features/notifications/data/notifications_repository.dart';
import 'package:nati_lotto/features/notifications/domain/models/app_notification.dart';
import 'package:nati_lotto/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:nati_lotto/features/support/data/support_repository.dart';
import 'package:nati_lotto/features/support/domain/models/support_models.dart';
import 'package:nati_lotto/features/support/presentation/providers/support_providers.dart';

/// Counts fetches, as a server answering for whoever is signed in would.
class _CountingBids implements BiddingRepository {
  int fetches = 0;
  @override
  Future<List<BidEntry>> fetchMyBids() async {
    fetches++;
    return const [];
  }

  // Nothing else is called in this test.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CountingNotifications extends DemoNotificationsRepository {
  int fetches = 0;
  @override
  Future<List<AppNotification>> fetchNotifications() {
    fetches++;
    return super.fetchNotifications();
  }
}

class _CountingSupport extends DemoSupportRepository {
  int fetches = 0;
  @override
  Future<List<SupportTicket>> fetchMyTickets() {
    fetches++;
    return super.fetchMyTickets();
  }
}

void main() {
  test(
    'another member signing in reloads bids, notifications and tickets',
    () async {
      final signedIn = StateProvider<String?>((ref) => 'usr_a');
      final bids = _CountingBids();
      final notes = _CountingNotifications();
      final support = _CountingSupport();
      final container = ProviderContainer(
        overrides: [
          sessionUserIdProvider.overrideWith((ref) => ref.watch(signedIn)),
          biddingRepositoryProvider.overrideWithValue(bids),
          notificationsRepositoryProvider.overrideWithValue(notes),
          supportRepositoryProvider.overrideWithValue(support),
        ],
      );
      addTearDown(container.dispose);
      // Keep them alive as the screens would.
      container.listen(myBidsProvider, (_, __) {});
      container.listen(notificationsProvider, (_, __) {});
      container.listen(supportTicketsProvider, (_, __) {});
      await container.read(myBidsProvider.future);
      await container.read(notificationsProvider.future);
      await container.read(supportTicketsProvider.future);
      expect([bids.fetches, notes.fetches, support.fetches], [1, 1, 1]);

      container.read(signedIn.notifier).state = 'usr_b';
      await container.read(myBidsProvider.future);
      await container.read(notificationsProvider.future);
      await container.read(supportTicketsProvider.future);
      expect([bids.fetches, notes.fetches, support.fetches], [2, 2, 2]);
    },
  );
}
