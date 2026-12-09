import 'package:equatable/equatable.dart';

enum SupportIssueCategory {
  paymentIssue,
  ticketOrBidIssue,
  winnerOrDelivery,
  accountVerification;

  String get label => switch (this) {
    SupportIssueCategory.paymentIssue => 'Payment or Reconciliation Issue',
    SupportIssueCategory.ticketOrBidIssue => 'Ticket or Bid Issue',
    SupportIssueCategory.winnerOrDelivery => 'Winner & Prize Delivery',
    SupportIssueCategory.accountVerification => 'Account & Verification',
  };
}

class SupportFaq extends Equatable {
  const SupportFaq({
    required this.id,
    required this.question,
    required this.answer,
    required this.category,
  });

  final String id;
  final String question;
  final String answer;
  final String category;

  @override
  List<Object?> get props => [id, question, answer, category];
}

class SupportTicket extends Equatable {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.subject,
    required this.description,
    required this.createdAt,
    required this.statusLabel,
    this.referenceCode,
    this.adminResponse,
  });

  final String id;
  final SupportIssueCategory category;
  final String subject;
  final String description;
  final DateTime createdAt;
  final String statusLabel;
  final String? referenceCode;

  /// The support team's latest reply, if any.
  final String? adminResponse;

  @override
  List<Object?> get props => [
    id,
    category,
    subject,
    description,
    createdAt,
    statusLabel,
    referenceCode,
    adminResponse,
  ];
}
