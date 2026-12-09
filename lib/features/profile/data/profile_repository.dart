import '../../../core/constants/auction_rules.dart';
import '../domain/models/payment_receipt.dart';

abstract interface class ProfileRepository {
  Future<List<PaymentReceipt>> fetchPaymentHistory();
}

class DemoProfileRepository implements ProfileRepository {
  DemoProfileRepository() {
    final now = DateTime.now();
    _receipts.addAll([
      PaymentReceipt(
        receiptId: 'RCP-2026-88412',
        providerReference: 'TELEBIRR-88412',
        ticketReference: 'NL-TKT-89241',
        auctionId: 'auc_macbook_m3',
        auctionTitle: 'MacBook Air 15" M3 (Midnight)',
        amountPaidEtb: AuctionRules.ticketPriceEtb,
        paymentMethod: 'Telebirr',
        status: ReceiptStatus.verified,
        issuedAt: now.subtract(const Duration(hours: 3)),
      ),
      PaymentReceipt(
        receiptId: 'RCP-2026-88290',
        providerReference: 'CBEBIRR-88290',
        ticketReference: 'NL-TKT-89105',
        auctionId: 'auc_macbook_m3',
        auctionTitle: 'MacBook Air 15" M3 (Midnight)',
        amountPaidEtb: AuctionRules.ticketPriceEtb,
        paymentMethod: 'CBE Birr',
        status: ReceiptStatus.verified,
        issuedAt: now.subtract(const Duration(hours: 6)),
      ),
      PaymentReceipt(
        receiptId: 'RCP-2026-86904',
        providerReference: 'CHAPA-86904',
        ticketReference: 'NL-TKT-87410',
        auctionId: 'auc_watch_closed',
        auctionTitle: 'Tissot Heritage Gold Chronograph',
        amountPaidEtb: AuctionRules.ticketPriceEtb,
        paymentMethod: 'Chapa Instant Pay',
        status: ReceiptStatus.verified,
        issuedAt: now.subtract(const Duration(days: 2)),
      ),
    ]);
  }

  final List<PaymentReceipt> _receipts = [];

  @override
  Future<List<PaymentReceipt>> fetchPaymentHistory() async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    return List<PaymentReceipt>.unmodifiable(_receipts);
  }

  void addReceipt(PaymentReceipt receipt) {
    _receipts.insert(0, receipt);
  }
}
