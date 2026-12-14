import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/config/domain/entities/condo_config.dart';
import 'package:test/features/lease/domain/services/lease_renewal_terms.dart';

void main() {
  group('LeaseRenewalTerms quick options', () {
    test('keeps both preferred terms when both fit', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
      );

      expect(terms.quickDurations(), <int>[6, 12]);
    });

    test('fills a narrow window the preferred terms miss', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 8, maxLeaseMonths: 10),
      );

      expect(terms.quickDurations(), <int>[8, 9, 10]);
    });

    test('returns exactly one option when min equals max', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 9, maxLeaseMonths: 9),
      );

      expect(terms.quickDurations(), <int>[9]);
    });

    test('caps a wide range and never leaves it', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 3, maxLeaseMonths: 60),
      );

      final options = terms.quickDurations();

      expect(options.length, lessThanOrEqualTo(5));
      expect(options.first, greaterThanOrEqualTo(3));
      expect(options.last, lessThanOrEqualTo(60));
      expect(options.toSet().length, options.length);
      expect(options, <int>[3, 6, 12, 24, 60]);
    });

    test('works with only a minimum configured', () {
      const terms = LeaseRenewalTerms(config: LeaseConfig(minLeaseMonths: 24));

      expect(terms.quickDurations(), <int>[24, 36]);
    });

    test('works with only a maximum configured', () {
      const terms = LeaseRenewalTerms(config: LeaseConfig(maxLeaseMonths: 6));

      expect(terms.quickDurations(), <int>[3, 6]);
    });

    test('has no options without configuration', () {
      const terms = LeaseRenewalTerms();

      expect(terms.quickDurations(), isEmpty);
    });

    test('has no options when the range is inverted', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 12, maxLeaseMonths: 6),
      );

      expect(terms.isValid, isFalse);
      expect(terms.quickDurations(), isEmpty);
    });
  });

  group('LeaseRenewalTerms defaults and validation', () {
    test('defaults to 12 months without configuration', () {
      expect(const LeaseRenewalTerms().defaultMonths, 12);
    });

    test('pulls the default into the configured range', () {
      expect(
        const LeaseRenewalTerms(config: LeaseConfig(minLeaseMonths: 24))
            .defaultMonths,
        24,
      );
      expect(
        const LeaseRenewalTerms(config: LeaseConfig(maxLeaseMonths: 6))
            .defaultMonths,
        6,
      );
      expect(
        const LeaseRenewalTerms(
          config: LeaseConfig(minLeaseMonths: 9, maxLeaseMonths: 9),
        ).defaultMonths,
        9,
      );
    });

    test('contains only months inside the range', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
      );

      expect(terms.contains(5), isFalse);
      expect(terms.contains(6), isTrue);
      expect(terms.contains(12), isTrue);
      expect(terms.contains(13), isFalse);
    });

    test('validates below, inside and above the range', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
      );

      expect(terms.validateMonths(5), contains('at least 6'));
      expect(terms.validateMonths(9), isNull);
      expect(terms.validateMonths(13), contains('exceed 12'));
    });

    test('validates an inverted configuration', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 12, maxLeaseMonths: 6),
      );

      expect(terms.validateMonths(9), isNotNull);
    });
  });

  group('LeaseRenewalTerms date window', () {
    test('earliest and latest stay within the configured months', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 6, maxLeaseMonths: 12),
      );
      final start = DateTime(2026, 1, 15);

      final earliest = terms.earliestEnd(start)!;
      final latest = terms.latestEnd(start)!;

      expect(terms.monthsBetween(start, earliest), 6);
      expect(terms.monthsBetween(start, latest), 12);
      expect(
        terms.monthsBetween(start, earliest.subtract(const Duration(days: 1))),
        5,
      );
      expect(
        terms.monthsBetween(start, latest.add(const Duration(days: 1))),
        13,
      );
    });

    test('month-end starts keep whole calendar months', () {
      const terms = LeaseRenewalTerms(
        config: LeaseConfig(minLeaseMonths: 1, maxLeaseMonths: 1),
      );
      final start = DateTime(2026, 1, 31);

      expect(terms.monthsBetween(start, terms.earliestEnd(start)!), 1);
      expect(terms.monthsBetween(start, terms.latestEnd(start)!), 1);
    });
  });
}
