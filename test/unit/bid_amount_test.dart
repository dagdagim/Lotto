import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/utils/bid_amount.dart';
import 'package:nati_lotto/core/utils/etb_formatter.dart';
import 'package:nati_lotto/core/utils/validators.dart';

void main() {
  group('BidAmount exact minor-unit decimal arithmetic', () {
    test('accepts required boundary values 0.01, 1.35, and 99.99', () {
      final minBid = BidAmount.parse('0.01');
      final midBid = BidAmount.parse('1.35');
      final maxBid = BidAmount.parse('99.99');

      expect(minBid.minorUnits, 1);
      expect(minBid.formatted, '0.01');
      expect(minBid.formattedWithCurrency, '0.01 ETB');

      expect(midBid.minorUnits, 135);
      expect(midBid.formatted, '1.35');
      expect(midBid.toApiDecimal(), '1.35');

      expect(maxBid.minorUnits, 9999);
      expect(maxBid.formatted, '99.99');

      expect(minBid.compareTo(midBid), lessThan(0));
      expect(midBid.compareTo(maxBid), lessThan(0));
    });

    test('rejects out-of-range and malformed bid amounts', () {
      const invalidInputs = [
        '',
        '0',
        '0.00',
        '100.00',
        '1.3',
        '1.355',
        '-0.01',
        'abc',
        '.50',
      ];

      for (final raw in invalidInputs) {
        expect(
          BidAmount.tryParse(raw),
          isNull,
          reason: 'Expected "$raw" to be rejected',
        );
        expect(
          Validators.validateBidAmount(raw),
          isNotNull,
          reason: 'Expected validator error for "$raw"',
        );
      }

      expect(Validators.validateBidAmount('0.01'), isNull);
      expect(Validators.validateBidAmount('1.35'), isNull);
      expect(Validators.validateBidAmount('99.99'), isNull);
    });
  });

  group('Ethiopian +251 phone and OTP validators', () {
    test('normalizes valid Ethiopian mobile formats into E.164 +251', () {
      expect(
        EtbFormatter.normalizeEthiopianPhone('0911245678'),
        '+251911245678',
      );
      expect(
        EtbFormatter.normalizeEthiopianPhone('911 245 678'),
        '+251911245678',
      );
      expect(
        EtbFormatter.normalizeEthiopianPhone('+251 71 234 5678'),
        '+251712345678',
      );
      expect(EtbFormatter.normalizeEthiopianPhone('0811245678'), isNull);
    });

    test('validates 6-digit OTP', () {
      expect(Validators.validateOtp('123456'), isNull);
      expect(Validators.validateOtp('12345'), isNotNull);
      expect(Validators.validateOtp('12ab56'), isNotNull);
    });
  });
}
