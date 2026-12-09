import '../domain/models/app_notification.dart';

abstract interface class NotificationsRepository {
  Future<List<AppNotification>> fetchNotifications();
  Future<void> markAsRead(String notificationId);
  Future<void> markAllRead();
}

class DemoNotificationsRepository implements NotificationsRepository {
  DemoNotificationsRepository() {
    final now = DateTime.now();
    _items.addAll([
      AppNotification(
        id: 'notif_seed_1',
        type: AppNotificationType.bidStatusChanged,
        title: 'Bid Status Changed: 2.40 ETB',
        body:
            'Another participant matched 2.40 ETB on MacBook Air 15" M3. Ticket NL-TKT-89105 is now DUPLICATE.',
        createdAt: now.subtract(const Duration(minutes: 42)),
        auctionId: 'auc_macbook_m3',
        ticketReference: 'NL-TKT-89105',
      ),
      AppNotification(
        id: 'notif_seed_2',
        type: AppNotificationType.auctionClosingSoon,
        title: 'Closing Soon: iPhone 16 Pro Max',
        body: 'Less than 3 hours left before bid finalization on LOT-2026-016.',
        createdAt: now.subtract(const Duration(hours: 2)),
        auctionId: 'auc_iphone_16_pm',
      ),
      AppNotification(
        id: 'notif_seed_3',
        type: AppNotificationType.paymentSuccess,
        title: '50 ETB Telebirr Receipt Confirmed',
        body: 'Receipt RCP-2026-88412 verified. Ticket NL-TKT-89241 is active.',
        createdAt: now.subtract(const Duration(hours: 3)),
        auctionId: 'auc_macbook_m3',
        ticketReference: 'NL-TKT-89241',
        isRead: true,
      ),
      AppNotification(
        id: 'notif_seed_4',
        type: AppNotificationType.bidAccepted,
        title: 'Bid Accepted: 1.35 ETB',
        body:
            'Your entry on MacBook Air 15" M3 is CURRENTLY UNIQUE. Remember: status can change until closure.',
        createdAt: now.subtract(const Duration(hours: 3)),
        auctionId: 'auc_macbook_m3',
        ticketReference: 'NL-TKT-89241',
        isRead: true,
      ),
      AppNotification(
        id: 'notif_seed_5',
        type: AppNotificationType.winnerAnnounced,
        title: 'Official Winner Announced: Tissot Chronograph',
        body:
            'Auction LOT-2026-011 closed and audited. Winning unique lowest bid was 0.37 ETB.',
        createdAt: now.subtract(const Duration(days: 1)),
        auctionId: 'auc_watch_closed',
        isRead: true,
      ),
      AppNotification(
        id: 'notif_seed_6',
        type: AppNotificationType.deliveryUpdate,
        title: 'Addis Ababa Pickup Desk Hours',
        body:
            'Bole Medhanialem prize collection desk is open Monday–Saturday 9:00 AM–5:30 PM EAT.',
        createdAt: now.subtract(const Duration(days: 2)),
        isRead: true,
      ),
    ]);
  }

  final List<AppNotification> _items = [];

  @override
  Future<List<AppNotification>> fetchNotifications() async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    return List<AppNotification>.unmodifiable(_items);
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    final idx = _items.indexWhere((n) => n.id == notificationId);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(isRead: true);
    }
  }

  void pushNotification(AppNotification notification) {
    _items.insert(0, notification);
  }
}
