import 'package:equatable/equatable.dart';

enum KycVerificationStatus {
  unverified,
  pendingReview,
  verified;

  String get label => switch (this) {
    KycVerificationStatus.unverified => 'Unverified',
    KycVerificationStatus.pendingReview => 'Under Review',
    KycVerificationStatus.verified => 'Verified',
  };
}

class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    this.bidStatusAlerts = true,
    this.closingSoonAlerts = true,
    this.winnerAnnouncements = true,
    this.paymentAndDelivery = true,
  });

  final bool bidStatusAlerts;
  final bool closingSoonAlerts;
  final bool winnerAnnouncements;
  final bool paymentAndDelivery;

  NotificationPreferences copyWith({
    bool? bidStatusAlerts,
    bool? closingSoonAlerts,
    bool? winnerAnnouncements,
    bool? paymentAndDelivery,
  }) {
    return NotificationPreferences(
      bidStatusAlerts: bidStatusAlerts ?? this.bidStatusAlerts,
      closingSoonAlerts: closingSoonAlerts ?? this.closingSoonAlerts,
      winnerAnnouncements: winnerAnnouncements ?? this.winnerAnnouncements,
      paymentAndDelivery: paymentAndDelivery ?? this.paymentAndDelivery,
    );
  }

  @override
  List<Object?> get props => [
    bidStatusAlerts,
    closingSoonAlerts,
    winnerAnnouncements,
    paymentAndDelivery,
  ];
}

class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.phoneE164,
    this.email,
    this.city = 'Addis Ababa',
    this.phoneVerified = false,
    this.kycStatus = KycVerificationStatus.unverified,
    this.winnerPublicConsent = false,
    this.notificationPreferences = const NotificationPreferences(),
  });

  final String id;
  final String fullName;
  final String phoneE164;
  final String? email;
  final String city;
  final bool phoneVerified;
  final KycVerificationStatus kycStatus;
  final bool winnerPublicConsent;
  final NotificationPreferences notificationPreferences;

  bool get needsProfileCompletion =>
      fullName.trim().isEmpty ||
      fullName == 'Geez Member' ||
      fullName == 'Nati Member';

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'Member' : parts.first;
  }

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'GB';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? phoneE164,
    String? email,
    String? city,
    bool? phoneVerified,
    KycVerificationStatus? kycStatus,
    bool? winnerPublicConsent,
    NotificationPreferences? notificationPreferences,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phoneE164: phoneE164 ?? this.phoneE164,
      email: email ?? this.email,
      city: city ?? this.city,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      kycStatus: kycStatus ?? this.kycStatus,
      winnerPublicConsent: winnerPublicConsent ?? this.winnerPublicConsent,
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
    );
  }

  @override
  List<Object?> get props => [
    id,
    fullName,
    phoneE164,
    email,
    city,
    phoneVerified,
    kycStatus,
    winnerPublicConsent,
    notificationPreferences,
  ];
}
