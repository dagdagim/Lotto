import '../../../core/utils/bid_amount.dart';
import '../domain/models/winner_announcement.dart';

abstract interface class WinnersRepository {
  Future<List<WinnerAnnouncement>> fetchWinners();
}

class DemoWinnersRepository implements WinnersRepository {
  @override
  Future<List<WinnerAnnouncement>> fetchWinners() async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final now = DateTime.now();

    return [
      WinnerAnnouncement(
        id: 'win_1',
        auctionId: 'auc_watch_closed',
        lotCode: 'LOT-2026-011',
        productTitle: 'Tissot Heritage Gold Chronograph',
        productImage: 'assets/images/products/chronograph_watch.jpg',
        retailValueEtb: 165000,
        winningBid: BidAmount.parse('0.37'),
        officialStatusLabel: 'Audited • Delivered',
        closedAt: now.subtract(const Duration(days: 1)),
        winnerDisplayLabel: 'Mekdes G.',
        winnerCity: 'Addis Ababa',
        totalVerifiedEntries: 1128,
        hasWinnerPublicConsent: true,
      ),
      WinnerAnnouncement(
        id: 'win_2',
        auctionId: 'auc_prev_mac',
        lotCode: 'LOT-2026-009',
        productTitle: 'MacBook Air 15" M3',
        productImage: 'assets/images/products/macbook_air_m3.jpg',
        retailValueEtb: 280000,
        winningBid: BidAmount.parse('1.14'),
        officialStatusLabel: 'Audited • Collected',
        closedAt: now.subtract(const Duration(days: 5)),
        winnerDisplayLabel: 'Yohannes M.',
        winnerCity: 'Hawassa',
        totalVerifiedEntries: 1654,
        hasWinnerPublicConsent: true,
      ),
      WinnerAnnouncement(
        id: 'win_3',
        auctionId: 'auc_prev_ps5',
        lotCode: 'LOT-2026-006',
        productTitle: 'PlayStation 5 Slim Bundle',
        productImage: 'assets/images/products/ps5_slim.jpg',
        retailValueEtb: 118000,
        winningBid: BidAmount.parse('0.63'),
        officialStatusLabel: 'Audited • Verified',
        closedAt: now.subtract(const Duration(days: 9)),
        winnerDisplayLabel: 'Protected Winner',
        winnerCity: 'Bahir Dar',
        totalVerifiedEntries: 932,
        hasWinnerPublicConsent: false,
      ),
    ];
  }
}
