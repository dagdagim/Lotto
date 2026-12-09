/// Non-negotiable domain constants for the Nati Lotto unique-lowest-bid
/// auction platform.
abstract final class AuctionRules {
  static const String currencyCode = 'ETB';
  static const String countryDialCode = '+251';

  /// Default ticket price for demo lots. Live lots carry their own price,
  /// set by the admin (Auction.ticketPriceEtb).
  static const int ticketPriceEtb = 50;
  static const int ticketPriceMinorUnits = 5000;

  /// Exact bid boundaries: 0.01 ETB (1 minor unit) to 99.99 ETB (9999 minor units).
  static const int minBidMinorUnits = 1;
  static const int maxBidMinorUnits = 9999;

  static const String minBidDisplay = '0.01';
  static const String maxBidDisplay = '99.99';

  static const int otpLength = 6;
  static const Duration otpResendCooldown = Duration(seconds: 45);

  /// Live auctions with 2 days (48h) or less remaining enter Flash Deals;
  /// admin-flagged flash lots also appear briefly using [defaultAdminFlashWindow].
  static const Duration flashThreshold = Duration(days: 2);
  static const Duration defaultAdminFlashWindow = Duration(minutes: 45);
}
