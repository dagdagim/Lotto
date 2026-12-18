import '../../features/notifications/data/notifications_repository.dart';
import '../../features/notifications/domain/models/app_notification.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/domain/models/payment_receipt.dart';
import '../../features/support/data/support_repository.dart';
import '../../features/support/domain/models/support_models.dart';
import '../../features/winners/data/winners_repository.dart';
import '../../features/winners/domain/models/winner_announcement.dart';
import '../utils/bid_amount.dart';
import 'api_client.dart';
import 'api_errors.dart';

DateTime _date(Object? value) => DateTime.parse(value as String).toLocal();

/// `GET /notifications`, `PATCH /notifications/:id/read`, `POST /notifications/read-all`.
class ApiNotificationsRepository implements NotificationsRepository {
  ApiNotificationsRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<AppNotification>> fetchNotifications() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/notifications');
    return res.data!.map((raw) {
      final j = raw as Map<String, dynamic>;
      return AppNotification(
        id: j['id'] as String,
        type:
            AppNotificationType.values.asNameMap()[j['type']] ??
            AppNotificationType.deliveryUpdate,
        title: j['title'] as String,
        body: j['body'] as String,
        createdAt: _date(j['createdAt']),
        isRead: j['isRead'] as bool? ?? false,
        auctionId: j['auctionId'] as String?,
        ticketReference: j['ticketReference'] as String?,
      );
    }).toList();
  });

  @override
  Future<void> markAsRead(String notificationId) => guardApi(() async {
    await _api.patch<dynamic>('/notifications/$notificationId/read');
  });

  @override
  Future<void> markAllRead() => guardApi(() async {
    await _api.post<dynamic>('/notifications/read-all');
  });
}

/// `GET /payments/receipts/me`.
class ApiProfileRepository implements ProfileRepository {
  ApiProfileRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<PaymentReceipt>> fetchPaymentHistory() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/payments/receipts/me');
    return res.data!.map((raw) {
      final j = raw as Map<String, dynamic>;
      return PaymentReceipt(
        receiptId: j['receiptId'] as String,
        providerReference: j['providerReference'] as String? ?? '',
        ticketReference: j['ticketReference'] as String? ?? '',
        ticketReferences:
            (j['ticketReferences'] as List<dynamic>?)?.cast<String>() ??
            [
              if ((j['ticketReference'] as String? ?? '').isNotEmpty)
                j['ticketReference'] as String,
            ],
        auctionId: j['auctionId'] as String,
        auctionTitle: j['auctionTitle'] as String,
        amountPaidEtb: (j['amountPaidEtb'] as num).toInt(),
        paymentMethod: j['paymentMethod'] as String,
        status:
            ReceiptStatus.values.asNameMap()[j['status']] ??
            ReceiptStatus.pendingReconciliation,
        issuedAt: _date(j['issuedAt']),
      );
    }).toList();
  });
}

/// `GET /support/faqs`, `GET /support/tickets`, `POST /support/tickets`,
/// `POST /support/tickets/:code/messages`.
class ApiSupportRepository implements SupportRepository {
  ApiSupportRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<SupportFaq>> fetchFaqs() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/support/faqs');
    return res.data!.map((raw) {
      final j = raw as Map<String, dynamic>;
      return SupportFaq(
        id: j['id'] as String,
        question: j['question'] as String,
        answer: j['answer'] as String,
        category: j['category'] as String,
      );
    }).toList();
  });

  @override
  Future<List<SupportTicket>> fetchMyTickets() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/support/tickets');
    return res.data!.map((j) => _ticket(j as Map<String, dynamic>)).toList();
  });

  @override
  Future<SupportTicket> submitIssue({
    required SupportIssueCategory category,
    required String subject,
    required String description,
    String? referenceCode,
  }) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/support/tickets',
      data: {
        'category': category.name,
        'subject': subject.trim(),
        'description': description.trim(),
        if (referenceCode != null && referenceCode.trim().isNotEmpty)
          'referenceCode': referenceCode.trim(),
      },
    );
    return _ticket(res.data!);
  });

  @override
  Future<SupportTicket> reply({
    required String ticketId,
    required String body,
  }) => guardApi(() async {
    final res = await _api.post<Map<String, dynamic>>(
      '/support/tickets/${Uri.encodeComponent(ticketId)}/messages',
      data: {'body': body.trim()},
    );
    return _ticket(res.data!);
  });

  SupportTicket _ticket(Map<String, dynamic> j) => SupportTicket(
    id: j['id'] as String,
    category:
        SupportIssueCategory.values.asNameMap()[j['category']] ??
        SupportIssueCategory.paymentIssue,
    subject: j['subject'] as String,
    description: j['description'] as String,
    createdAt: _date(j['createdAt']),
    statusLabel: j['statusLabel'] as String,
    referenceCode: j['referenceCode'] as String?,
    adminResponse: j['adminResponse'] as String?,
    messages: [
      for (final raw in j['messages'] as List<dynamic>? ?? const [])
        SupportMessage(
          id: (raw as Map<String, dynamic>)['id'] as String,
          fromSupport: raw['author'] == 'support',
          body: raw['body'] as String,
          createdAt: _date(raw['createdAt']),
        ),
    ],
  );
}

/// `GET /winners`: audited, published results only.
class ApiWinnersRepository implements WinnersRepository {
  ApiWinnersRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<WinnerAnnouncement>> fetchWinners() => guardApi(() async {
    final res = await _api.get<List<dynamic>>('/winners');
    return res.data!.map((raw) {
      final j = raw as Map<String, dynamic>;
      return WinnerAnnouncement(
        id: j['id'] as String,
        auctionId: j['auctionId'] as String,
        lotCode: j['lotCode'] as String,
        productTitle: j['productTitle'] as String,
        productImage: _api.resolveMedia(j['productImage'] as String? ?? ''),
        retailValueEtb: (j['retailValueEtb'] as num).toInt(),
        winningBid: BidAmount.parse(j['winningBid'] as String),
        officialStatusLabel: j['officialStatusLabel'] as String,
        closedAt: _date(j['closedAt']),
        winnerDisplayLabel: j['winnerDisplayLabel'] as String,
        winnerCity: j['winnerCity'] as String? ?? '',
        totalVerifiedEntries: (j['totalVerifiedEntries'] as num).toInt(),
        hasWinnerPublicConsent: j['hasWinnerPublicConsent'] as bool? ?? false,
      );
    }).toList();
  });
}
