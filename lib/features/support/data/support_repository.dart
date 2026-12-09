import '../domain/models/support_models.dart';

abstract interface class SupportRepository {
  Future<List<SupportFaq>> fetchFaqs();
  Future<List<SupportTicket>> fetchMyTickets();
  Future<SupportTicket> submitIssue({
    required SupportIssueCategory category,
    required String subject,
    required String description,
    String? referenceCode,
  });
}

class DemoSupportRepository implements SupportRepository {
  final List<SupportTicket> _tickets = [
    SupportTicket(
      id: 'SUP-2026-104',
      category: SupportIssueCategory.winnerOrDelivery,
      subject: 'Regional courier delivery question',
      description: 'Confirmed insured delivery coverage for Hawassa winners.',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      statusLabel: 'Resolved',
    ),
  ];

  @override
  Future<List<SupportFaq>> fetchFaqs() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return const [
      SupportFaq(
        id: 'faq_1',
        category: 'Auction Rules',
        question: 'How is a winner selected in Nati Lotto?',
        answer:
            'After an auction closes and all payments finalize, the backend counts every accepted bid amount globally across the entire auction. The participant holding the lowest bid amount between 0.01 ETB and 99.99 ETB submitted exactly once wins.',
      ),
      SupportFaq(
        id: 'faq_2',
        category: 'Privacy & Fairness',
        question: 'Why can I not see if a number is unique before paying?',
        answer:
            'To keep auctions strictly fair and prevent manipulation, bid frequency is private before submission. Your status (CURRENTLY UNIQUE or DUPLICATE) is calculated and revealed only after your ticket payment is verified and accepted.',
      ),
      SupportFaq(
        id: 'faq_3',
        category: 'Payments',
        question:
            'What happens if Telebirr or CBE Birr debits me during a timeout?',
        answer:
            'Every checkout uses an idempotency key and server-side webhook verification. If payment succeeds while ticket issuance is interrupted, our reconciliation service safely retries ticket assignment or automatically triggers a full ticket refund.',
      ),
      SupportFaq(
        id: 'faq_4',
        category: 'Status Changes',
        question: 'Why did my CURRENTLY UNIQUE bid change to DUPLICATE?',
        answer:
            'Uniqueness is provisional until the auction closes. If another participant later submits an accepted bid for the exact same ETB amount, both bids become DUPLICATE and you receive an immediate alert.',
      ),
      SupportFaq(
        id: 'faq_5',
        category: 'Prizes',
        question: 'Is there any guarantee of winning an auction?',
        answer:
            'No. Nati Lotto never guarantees a win. Multiple entries increase participation, and if no bid amount appears exactly once when the auction closes, no winner is declared unless an explicit fallback rule is published for that lot.',
      ),
    ];
  }

  @override
  Future<List<SupportTicket>> fetchMyTickets() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return List<SupportTicket>.unmodifiable(_tickets);
  }

  @override
  Future<SupportTicket> submitIssue({
    required SupportIssueCategory category,
    required String subject,
    required String description,
    String? referenceCode,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final ticket = SupportTicket(
      id: 'SUP-2026-${105 + _tickets.length}',
      category: category,
      subject: subject.trim(),
      description: description.trim(),
      createdAt: DateTime.now(),
      statusLabel: 'Open • Assigned to Payments & Integrity Team',
      referenceCode: referenceCode?.trim().isEmpty == true
          ? null
          : referenceCode?.trim(),
    );
    _tickets.insert(0, ticket);
    return ticket;
  }
}
