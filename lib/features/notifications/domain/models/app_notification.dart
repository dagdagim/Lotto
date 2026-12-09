import 'package:equatable/equatable.dart';

enum AppNotificationType {
  paymentSuccess,
  bidAccepted,
  bidStatusChanged,
  auctionClosingSoon,
  resultsAvailable,
  winnerAnnounced,
  deliveryUpdate,
  newAuction;

  String get label => switch (this) {
    AppNotificationType.paymentSuccess => 'Payment Verified',
    AppNotificationType.bidAccepted => 'Bid Accepted',
    AppNotificationType.bidStatusChanged => 'Status Changed',
    AppNotificationType.auctionClosingSoon => 'Closing Soon',
    AppNotificationType.resultsAvailable => 'Results Ready',
    AppNotificationType.winnerAnnounced => 'Winner Official',
    AppNotificationType.deliveryUpdate => 'Delivery Update',
    AppNotificationType.newAuction => 'New Prize',
  };
}

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
    this.auctionId,
    this.ticketReference,
  });

  final String id;
  final AppNotificationType type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool isRead;
  final String? auctionId;
  final String? ticketReference;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      createdAt: createdAt,
      isRead: isRead ?? this.isRead,
      auctionId: auctionId,
      ticketReference: ticketReference,
    );
  }

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    body,
    createdAt,
    isRead,
    auctionId,
    ticketReference,
  ];
}
