import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/config/domain/entities/condo_config.dart';

void main() {
  group('LeaseConfig duration limits', () {
    test('parses min and max from the API payload', () {
      final config = LeaseConfig.fromJson(<String, dynamic>{
        'min_lease_months': 6,
        'max_lease_months': '12',
      });

      expect(config.minLeaseMonths, 6);
      expect(config.maxLeaseMonths, 12);
      expect(config.effectiveMinLeaseMonths, 6);
      expect(config.effectiveMaxLeaseMonths, 12);
    });

    test('missing and false values stay unset', () {
      final config = LeaseConfig.fromJson(<String, dynamic>{
        'min_lease_months': false,
      });

      expect(config.effectiveMinLeaseMonths, isNull);
      expect(config.effectiveMaxLeaseMonths, isNull);
    });

    test('zero and negative values are not effective limits', () {
      const config = LeaseConfig(minLeaseMonths: 0, maxLeaseMonths: -3);

      expect(config.effectiveMinLeaseMonths, isNull);
      expect(config.effectiveMaxLeaseMonths, isNull);
    });

    test('rejects terms below the minimum', () {
      const config = LeaseConfig(minLeaseMonths: 6);

      expect(
        config.validateRenewalMonths(5),
        'Lease renewal must be at least 6 months.',
      );
    });

    test('rejects terms above the maximum', () {
      const config = LeaseConfig(maxLeaseMonths: 12);

      expect(
        config.validateRenewalMonths(13),
        'Lease renewal cannot exceed 12 months.',
      );
    });

    test('accepts terms inside the range', () {
      const config = LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12);

      expect(config.validateRenewalMonths(6), isNull);
      expect(config.validateRenewalMonths(9), isNull);
      expect(config.validateRenewalMonths(12), isNull);
    });

    test('flags an inverted range instead of silently passing', () {
      const config = LeaseConfig(minLeaseMonths: 12, maxLeaseMonths: 6);

      expect(config.hasValidLeaseRange, isFalse);
      expect(config.validateRenewalMonths(9), isNotNull);
      expect(config.validateRenewalMonths(12), isNotNull);
    });

    test('cache round trip keeps both limits', () {
      const config = LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12);

      final restored = LeaseConfig.fromJson(config.toJson());

      expect(restored.effectiveMinLeaseMonths, 6);
      expect(restored.effectiveMaxLeaseMonths, 12);
    });
  });
}
