import '../constants/auction_rules.dart';
import 'bid_amount.dart';
import 'etb_formatter.dart';

/// Accessible, cause-and-fix validation helpers for forms and bid inputs.
abstract final class Validators {
  static String? validateEthiopianPhone(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Enter your Ethiopian mobile number (starts with 9 or 7).';
    }
    final normalized = EtbFormatter.normalizeEthiopianPhone(raw);
    if (normalized == null) {
      return 'Use 9 digits starting with 9 or 7, e.g. 91 234 5678.';
    }
    return null;
  }

  static String? validateEmail(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Enter your email address.';
    }
    final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailPattern.hasMatch(raw)) {
      return 'Enter a valid email like name@example.com.';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Enter your password.';
    }
    if (raw.length < 8) {
      return 'Password must be at least 8 characters long.';
    }
    return null;
  }

  static String? validateFullName(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Enter your full name.';
    }
    if (raw.length < 2) {
      return 'Name must be at least 2 characters.';
    }
    return null;
  }

  static String? validateOtp(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.isEmpty) {
      return 'Enter the 6-digit verification code sent to your phone.';
    }
    if (!RegExp(r'^\d{6}$').hasMatch(digits)) {
      return 'Code must be exactly ${AuctionRules.otpLength} digits.';
    }
    return null;
  }

  /// Validates bid amounts strictly between `0.01` and `99.99` with two decimals.
  static String? validateBidAmount(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Enter a bid amount between 0.01 and 99.99 ETB.';
    }
    if (!RegExp(r'^\d{1,2}\.\d{2}$').hasMatch(raw)) {
      return 'Use two decimal places (e.g. 0.01, 1.35, or 99.99).';
    }
    final parsed = BidAmount.tryParse(raw);
    if (parsed == null) {
      return 'Bid must be from 0.01 to 99.99 ETB.';
    }
    return null;
  }

  static String? validateRequiredText(
    String? value, {
    required String fieldLabel,
    int minLength = 4,
  }) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Please enter $fieldLabel.';
    }
    if (raw.length < minLength) {
      return '$fieldLabel must be at least $minLength characters.';
    }
    return null;
  }
}
