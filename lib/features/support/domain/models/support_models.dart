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

/// One message in a support conversation after the opening question.
class SupportMessage extends Equatable {
  const SupportMessage({
    required this.id,
    required this.fromSupport,
    required this.body,
    required this.createdAt,
  });

  final String id;

  /// Written by the Nati Lotto support team; otherwise by the member.
  final bool fromSupport;
  final String body;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, fromSupport, body, createdAt];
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
    this.messages = const [],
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

  /// The conversation after [description], oldest first.
  final List<SupportMessage> messages;

  /// What to show under the question: the conversation, or, from a server
  /// that only keeps the latest reply, that reply.
  List<SupportMessage> get thread {
    if (messages.isNotEmpty || adminResponse == null) return messages;
    return [
      SupportMessage(
        id: '$id-reply',
        fromSupport: true,
        body: adminResponse!,
        createdAt: createdAt,
      ),
    ];
  }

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
    messages,
  ];
}
