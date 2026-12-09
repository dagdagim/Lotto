import 'package:equatable/equatable.dart';

import '../constants/auction_rules.dart';

/// Exact integer-backed monetary value object for bid amounts (0.01 - 99.99 ETB).
///
/// Uses minor units (1..9999 santim) so comparisons, sorting, equality, and
/// serialization never suffer from IEEE-754 floating-point precision errors.
/// Maps 1:1 to PostgreSQL `NUMERIC(4,2)`.
class BidAmount extends Equatable implements Comparable<BidAmount> {
  const BidAmount._(this.minorUnits);

  /// Integer minor units from 1 (`0.01 ETB`) to 9999 (`99.99 ETB`).
  final int minorUnits;

  static final RegExp _strictTwoDecimalsPattern = RegExp(r'^\d{1,2}\.\d{2}$');

  static const BidAmount min = BidAmount._(AuctionRules.minBidMinorUnits);
  static const BidAmount max = BidAmount._(AuctionRules.maxBidMinorUnits);

  factory BidAmount.fromMinorUnits(int minorUnits) {
    if (minorUnits < AuctionRules.minBidMinorUnits ||
        minorUnits > AuctionRules.maxBidMinorUnits) {
      throw RangeError.range(
        minorUnits,
        AuctionRules.minBidMinorUnits,
        AuctionRules.maxBidMinorUnits,
        'minorUnits',
        'Bid amount must be between 0.01 and 99.99 ETB.',
      );
    }
    return BidAmount._(minorUnits);
  }

  /// Parses an input string requiring exact two-decimal format (`0.01`..`99.99`).
  static BidAmount? tryParse(String raw) {
    final trimmed = raw.trim().replaceAll(',', '');
    if (!_strictTwoDecimalsPattern.hasMatch(trimmed)) {
      return null;
    }

    final parts = trimmed.split('.');
    final whole = int.tryParse(parts[0]);
    final fraction = int.tryParse(parts[1]);
    if (whole == null || fraction == null) {
      return null;
    }

    final totalMinor = (whole * 100) + fraction;
    if (totalMinor < AuctionRules.minBidMinorUnits ||
        totalMinor > AuctionRules.maxBidMinorUnits) {
      return null;
    }

    return BidAmount._(totalMinor);
  }

  /// Parses strict two-decimal string or throws [FormatException].
  factory BidAmount.parse(String raw) {
    final parsed = tryParse(raw);
    if (parsed == null) {
      throw FormatException(
        'Invalid bid amount "$raw". Expected 0.01 to 99.99 with two decimals.',
      );
    }
    return parsed;
  }

  int get wholeBirr => minorUnits ~/ 100;
  int get santim => minorUnits % 100;

  /// Canonical PostgreSQL NUMERIC(4,2) string representation, e.g. `"1.35"`.
  String get formatted {
    final whole = wholeBirr.toString();
    final frac = santim.toString().padLeft(2, '0');
    return '$whole.$frac';
  }

  String get formattedWithCurrency => '$formatted ${AuctionRules.currencyCode}';

  String toApiDecimal() => formatted;

  @override
  int compareTo(BidAmount other) => minorUnits.compareTo(other.minorUnits);

  @override
  List<Object?> get props => [minorUnits];

  @override
  String toString() => formattedWithCurrency;
}
