import 'package:intl/intl.dart';

import '../constants/auction_rules.dart';

/// Locale-aware formatters for ETB currency, countdowns, and Ethiopian phones.
abstract final class EtbFormatter {
  static final NumberFormat _wholeEtb = NumberFormat('#,##0', 'en_US');

  static String formatWholeEtb(int amount) {
    return '${_wholeEtb.format(amount)} ${AuctionRules.currencyCode}';
  }

  static String formatMinorUnits(int minorUnits) {
    final negative = minorUnits < 0;
    final absUnits = minorUnits.abs();
    final whole = absUnits ~/ 100;
    final frac = (absUnits % 100).toString().padLeft(2, '0');
    final sign = negative ? '-' : '';
    return '$sign${_wholeEtb.format(whole)}.$frac ${AuctionRules.currencyCode}';
  }

  static String formatCountdown(Duration remaining) {
    if (remaining <= Duration.zero) {
      return 'Ended';
    }
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final minutes = remaining.inMinutes % 60;
    final seconds = remaining.inSeconds % 60;

    if (days > 0) {
      return '${days}d ${hours.toString().padLeft(2, '0')}h '
          '${minutes.toString().padLeft(2, '0')}m';
    }
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  static String formatShortDate(DateTime date) {
    return DateFormat('MMM d, y').format(date.toLocal());
  }

  static String formatDateTime(DateTime date) {
    return DateFormat('MMM d, y • h:mm a').format(date.toLocal());
  }

  /// Normalizes Ethiopian phone input (`0911223344`, `911223344`, `+251 911...`)
  /// into canonical E.164 `+2519XXXXXXXX` or `+2517XXXXXXXX`.
  static String? normalizeEthiopianPhone(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.isEmpty) {
      return null;
    }

    String local;
    if (cleaned.startsWith('+251')) {
      local = cleaned.substring(4);
    } else if (cleaned.startsWith('251')) {
      local = cleaned.substring(3);
    } else if (cleaned.startsWith('0')) {
      local = cleaned.substring(1);
    } else {
      local = cleaned;
    }

    if (!RegExp(r'^[79]\d{8}$').hasMatch(local)) {
      return null;
    }
    return '+251$local';
  }

  static String formatEthiopianPhoneDisplay(String e164) {
    final normalized = normalizeEthiopianPhone(e164);
    if (normalized == null) {
      return e164;
    }
    final local = normalized.substring(4);
    return '+251 ${local.substring(0, 2)} ${local.substring(2, 5)} ${local.substring(5)}';
  }
}
