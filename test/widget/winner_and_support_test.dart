import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/providers/app_providers.dart';
import 'package:nati_lotto/core/theme/nati_colors.dart';
import 'package:nati_lotto/core/theme/nati_theme.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/features/auth/presentation/providers/auth_controller.dart';
import 'package:nati_lotto/features/bidding/domain/models/bid_entry.dart';
import 'package:nati_lotto/features/bidding/presentation/widgets/winning_number_strip.dart';
import 'package:nati_lotto/features/support/data/support_repository.dart';
import 'package:nati_lotto/features/support/domain/models/support_models.dart';
import 'package:nati_lotto/features/support/presentation/providers/support_providers.dart';

BidEntry _bid(BidStatus status, {String? winning}) => BidEntry(
  id: 'bid_1',
  auctionId: 'auc_1',
  auctionTitle: 'PS5 Slim',
  auctionImage: '',
  ticketReference: 'GB-TKT-1',
  receiptId: 'RCP-1',
  amount: BidAmount.parse('0.37'),
  ticketPriceEtb: 40,
  status: status,
  submittedAt: DateTime(2026, 12, 1),
  auctionClosesAt: DateTime(2026, 12, 2),
  winningAmount: winning == null ? null : BidAmount.parse(winning),
);

Widget _host(Widget child) => MaterialApp(
  theme: NatiTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('WinningNumberStrip', () {
    testWidgets('shows the winning number in green on a losing bid', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(WinningNumberStrip(bid: _bid(BidStatus.notWon, winning: '0.05'))),
      );
      expect(find.text('WINNING NUMBER'), findsOneWidget);
      final amount = tester.widget<Text>(find.text('0.05 ETB'));
      expect(amount.style?.color, NatiColors.light.successText);
    });

    testWidgets('marks the member\'s own winning bid', (tester) async {
      await tester.pumpWidget(
        _host(WinningNumberStrip(bid: _bid(BidStatus.won, winning: '0.37'))),
      );
      expect(find.text('WINNING NUMBER • YOUR BID'), findsOneWidget);
    });

    testWidgets('says so when the prize closed without a winner', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(WinningNumberStrip(bid: _bid(BidStatus.closedNoWinner))),
      );
      expect(
        find.text('No winning number: no bid amount was unique'),
        findsOneWidget,
      );
    });
  });

  group('support conversation', () {
    test('a ticket from an older server shows its single reply', () {
      final ticket = SupportTicket(
        id: 'SUP-1',
        category: SupportIssueCategory.paymentIssue,
        subject: 'Top-up',
        description: 'Where is my top-up?',
        createdAt: DateTime(2026, 12, 1),
        statusLabel: 'In progress',
        adminResponse: 'Send the transaction ID please.',
      );
      expect(ticket.thread.single.fromSupport, isTrue);
      expect(ticket.thread.single.body, 'Send the transaction ID please.');
    });

    test('a member reply is added to the same ticket', () async {
      final container = ProviderContainer(
        overrides: [
          supportRepositoryProvider.overrideWithValue(DemoSupportRepository()),
          sessionUserIdProvider.overrideWithValue('usr_demo_dawit'),
        ],
      );
      addTearDown(container.dispose);
      final before = await container.read(supportTicketsProvider.future);
      final id = before.first.id;

      await container
          .read(supportTicketsProvider.notifier)
          .reply(ticketId: id, body: 'Any news on the courier?');

      final after = container.read(supportTicketsProvider).requireValue;
      expect(after.length, before.length);
      final last = after.firstWhere((t) => t.id == id).thread.last;
      expect(last.fromSupport, isFalse);
      expect(last.body, 'Any news on the courier?');
    });
  });
}
