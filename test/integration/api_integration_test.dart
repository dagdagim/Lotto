// Runs the app's API repositories against a live Nati Lotto backend.
//
//   NATI_API_TEST_URL=http://127.0.0.1:4100/v1 flutter test test/integration
//
// Skipped when NATI_API_TEST_URL is not set. Needs a seeded database
// (`npm run db:seed -- --reset` in /backend).
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/errors/app_failure.dart';
import 'package:nati_lotto/core/network/api_client.dart';
import 'package:nati_lotto/core/network/api_repositories.dart';
import 'package:nati_lotto/core/network/token_store.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/features/auctions/data/api_auction_repository.dart';
import 'package:nati_lotto/features/auctions/domain/models/auction.dart';
import 'package:nati_lotto/features/auth/data/api_auth_repository.dart';
import 'package:nati_lotto/features/bidding/data/api_bidding_repository.dart';
import 'package:nati_lotto/features/bidding/data/bidding_repository.dart';
import 'package:nati_lotto/features/bidding/domain/models/bid_entry.dart';
import 'package:nati_lotto/features/bidding/domain/models/payment_intent.dart';
import 'package:nati_lotto/features/support/domain/models/support_models.dart';

void main() {
  final baseUrl = Platform.environment['NATI_API_TEST_URL'];

  group(
    'Live API',
    () {
      late TokenStore tokens;
      late ApiClient api;

      setUpAll(() {
        FlutterSecureStorage.setMockInitialValues({});
        tokens = TokenStore();
        api = ApiClient(
          config: AppConfig(
            apiBaseUrl: baseUrl!,
            supabaseUrl: '',
            supabaseAnonKey: '',
            useDemoData: false,
            environmentName: 'test',
          ),
          tokenProvider: () => tokens.token,
        );
      });

      test('sign in, bid, and read everything back', () async {
        final auth = ApiAuthRepository(api, tokens);

        await expectLater(
          auth.signInWithEmail(
            email: 'dawit.tadesse@example.et',
            password: 'nope-nope',
          ),
          throwsA(isA<AuthFailure>()),
        );

        final me = await auth.signInWithEmail(
          email: 'dawit.tadesse@example.et',
          password: 'DemoUser123',
        );
        expect(me.fullName, 'Dawit Tadesse');
        expect(tokens.token, isNotNull);
        expect((await auth.restoreSession())?.id, me.id);

        final auctions = await ApiAuctionRepository(api).fetchAuctions();
        final live = auctions.where((a) => a.isAcceptingBids).toList();
        expect(live, isNotEmpty);
        final superBids = live.where((a) => a.isSuperBid).toList();
        expect(superBids, hasLength(1), reason: 'one Super Bid at a time');
        expect(auctions.first.primaryImage, startsWith('http'));

        final lot = live.firstWhere((a) => !a.isSuperBid);
        final bidding = ApiBiddingRepository(api);
        final key = 'it-${DateTime.now().microsecondsSinceEpoch}';
        final existingAmounts = (await bidding.fetchMyBids())
            .where((bid) => bid.auctionId == lot.id)
            .map((bid) => bid.amount.minorUnits)
            .toSet();
        final availableAmounts = List.generate(9999, (index) => index + 1)
            .where((amount) => !existingAmounts.contains(amount))
            .take(4)
            .map(BidAmount.fromMinorUnits)
            .toList();
        final batchAmounts = availableAmounts.skip(1).take(2).toList();
        final declinedAmount = availableAmounts[3];
        final phases = <PaymentVerificationPhase>[];
        final result = await bidding.submitVerifiedBid(
          auction: lot,
          amount: availableAmounts[0],
          paymentMethod: PaymentProviderMethod.telebirr,
          idempotencyKey: key,
          onPhaseChanged: phases.add,
        );
        expect(result.bidEntry.auctionId, lot.id);
        expect(
          result.bidEntry.status,
          isIn([BidStatus.currentlyUnique, BidStatus.duplicate]),
        );
        expect(phases.last, PaymentVerificationPhase.accepted);

        // Same key again: same ticket, no second charge.
        final replay = await bidding.submitVerifiedBid(
          auction: lot,
          amount: availableAmounts[0],
          paymentMethod: PaymentProviderMethod.telebirr,
          idempotencyKey: key,
        );
        expect(
          replay.bidEntry.ticketReference,
          result.bidEntry.ticketReference,
        );

        final batchKey = '$key-batch';
        final batch = await bidding.submitVerifiedBids(
          auction: lot,
          amounts: batchAmounts,
          paymentMethod: PaymentProviderMethod.telebirr,
          idempotencyKey: batchKey,
        );
        expect(batch.bids, hasLength(2));
        expect(batch.totalPaidEtb, lot.ticketPriceEtb * 2);
        expect(
          batch.bids.map((bid) => bid.ticketReference).toSet(),
          hasLength(2),
        );
        final batchReplay = await bidding.submitVerifiedBids(
          auction: lot,
          amounts: batchAmounts,
          paymentMethod: PaymentProviderMethod.telebirr,
          idempotencyKey: batchKey,
        );
        expect(
          batchReplay.bids.map((bid) => bid.ticketReference).toList(),
          batch.bids.map((bid) => bid.ticketReference).toList(),
        );

        await expectLater(
          bidding.submitVerifiedBid(
            auction: lot,
            amount: declinedAmount,
            paymentMethod: PaymentProviderMethod.chapa,
            idempotencyKey: '$key-declined',
            demoOutcome: SimulatedPaymentOutcome.providerDeclined,
          ),
          throwsA(isA<PaymentFailure>()),
        );

        final closed = auctions.firstWhere(
          (a) => a.status == AuctionStatus.completed,
        );
        await expectLater(
          bidding.submitVerifiedBid(
            auction: closed,
            amount: BidAmount.parse('1.11'),
            paymentMethod: PaymentProviderMethod.telebirr,
            idempotencyKey: '$key-closed',
          ),
          throwsA(isA<AuctionClosedFailure>()),
        );

        final myBids = await bidding.fetchMyBids();
        expect(
          myBids.map((b) => b.ticketReference),
          contains(result.bidEntry.ticketReference),
        );

        final receipts = await ApiProfileRepository(api).fetchPaymentHistory();
        expect(
          receipts.map((r) => r.ticketReference),
          contains(result.bidEntry.ticketReference),
        );

        final notifications = ApiNotificationsRepository(api);
        final inbox = await notifications.fetchNotifications();
        expect(
          inbox.map((notification) => notification.ticketReference),
          contains(result.bidEntry.ticketReference),
        );
        await notifications.markAllRead();
        expect(
          (await notifications.fetchNotifications()).every((n) => n.isRead),
          isTrue,
        );

        final winners = await ApiWinnersRepository(api).fetchWinners();
        expect(winners, isNotEmpty);

        final support = ApiSupportRepository(api);
        expect(await support.fetchFaqs(), isNotEmpty);
        final ticket = await support.submitIssue(
          category: SupportIssueCategory.ticketOrBidIssue,
          subject: 'Integration test',
          description: 'Filed by the Flutter integration test.',
        );
        expect(
          (await support.fetchMyTickets()).map((t) => t.id),
          contains(ticket.id),
        );

        final updated = await auth.updateProfile(
          me.copyWith(
            city: 'Adama',
            notificationPreferences: me.notificationPreferences.copyWith(
              closingSoonAlerts: false,
            ),
          ),
        );
        expect(updated.city, 'Adama');
        expect(updated.notificationPreferences.closingSoonAlerts, isFalse);
        await auth.updateProfile(me);

        await auth.signOut();
        expect(tokens.token, isNull);
      });
    },
    skip: baseUrl == null
        ? 'Set NATI_API_TEST_URL to run against a live API'
        : false,
  );
}
