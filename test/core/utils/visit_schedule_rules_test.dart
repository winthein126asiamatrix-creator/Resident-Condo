import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/utils/visit_schedule_rules.dart';

void main() {
  // 03:30 UTC is 10:00 in Asia/Yangon (UTC+06:30).
  final now = DateTime.utc(2026, 12, 22, 3, 30);
  final today = DateTime(2026, 12, 22);
  final tomorrow = DateTime(2026, 12, 23);
  final yesterday = DateTime(2026, 12, 21);

  group('condo clock', () {
    test('today and the current time use Asia/Yangon, not UTC', () {
      expect(VisitScheduleRules.todayInCondo(now), today);
      expect(
        VisitScheduleRules.nowInCondo(now).hour,
        10,
      );
    });

    test('the Yangon midnight boundary is at 17:30 UTC', () {
      final before = DateTime.utc(2026, 12, 21, 17, 29);
      final atMidnight = DateTime.utc(2026, 12, 21, 17, 30);

      expect(VisitScheduleRules.todayInCondo(before), yesterday);
      expect(VisitScheduleRules.todayInCondo(atMidnight), today);
    });

    test('a wall clock converts to the correct UTC API instant', () {
      final utc = VisitScheduleRules.toUtc(
        today,
        const TimeOfDay(hour: 10, minute: 0),
      );

      expect(utc, DateTime.utc(2026, 12, 22, 3, 30));
      expect(utc!.isUtc, isTrue);
      expect(
        VisitScheduleRules.wallClock(
          today,
          const TimeOfDay(hour: 10, minute: 0),
        )!.hour,
        10,
      );
    });
  });

  group('arrival validation', () {
    test('rejects a past date', () {
      expect(
        VisitScheduleRules.validateArrival(
          date: yesterday,
          time: const TimeOfDay(hour: 23, minute: 0),
          now: now,
        ),
        'Arrival date cannot be in the past.',
      );
    });

    test('rejects a past time when the date is today', () {
      expect(
        VisitScheduleRules.validateArrival(
          date: today,
          time: const TimeOfDay(hour: 9, minute: 59),
          now: now,
        ),
        'Arrival time cannot be in the past.',
      );
    });

    test('accepts the current time and later times today', () {
      expect(
        VisitScheduleRules.validateArrival(
          date: today,
          time: const TimeOfDay(hour: 10, minute: 0),
          now: now,
        ),
        isNull,
      );
      expect(
        VisitScheduleRules.validateArrival(
          date: today,
          time: const TimeOfDay(hour: 10, minute: 1),
          now: now,
        ),
        isNull,
      );
    });

    test('accepts any time on a future date', () {
      expect(
        VisitScheduleRules.validateArrival(
          date: tomorrow,
          time: const TimeOfDay(hour: 0, minute: 0),
          now: now,
        ),
        isNull,
      );
    });

    test('requires both date and time', () {
      expect(
        VisitScheduleRules.validateArrival(now: now),
        'Select arrival date and time.',
      );
    });
  });

  group('departure validation', () {
    test('rejects a past date', () {
      expect(
        VisitScheduleRules.validateDeparture(
          arrivalDate: today,
          arrivalTime: const TimeOfDay(hour: 10, minute: 0),
          departureDate: yesterday,
          departureTime: const TimeOfDay(hour: 23, minute: 0),
          now: now,
        ),
        'Departure date cannot be in the past.',
      );
    });

    test('must be strictly later than arrival', () {
      expect(
        VisitScheduleRules.validateDeparture(
          arrivalDate: today,
          arrivalTime: const TimeOfDay(hour: 10, minute: 0),
          departureDate: today,
          departureTime: const TimeOfDay(hour: 10, minute: 0),
          now: now,
        ),
        'Expected departure must be after arrival.',
      );
      expect(
        VisitScheduleRules.validateDeparture(
          arrivalDate: today,
          arrivalTime: const TimeOfDay(hour: 10, minute: 0),
          departureDate: today,
          departureTime: const TimeOfDay(hour: 9, minute: 59),
          now: now,
        ),
        'Expected departure must be after arrival.',
      );
      expect(
        VisitScheduleRules.validateDeparture(
          arrivalDate: today,
          arrivalTime: const TimeOfDay(hour: 10, minute: 0),
          departureDate: today,
          departureTime: const TimeOfDay(hour: 10, minute: 1),
          now: now,
        ),
        isNull,
      );
    });

    test('handles a visit crossing Yangon midnight', () {
      expect(
        VisitScheduleRules.validateDeparture(
          arrivalDate: today,
          arrivalTime: const TimeOfDay(hour: 23, minute: 30),
          departureDate: tomorrow,
          departureTime: const TimeOfDay(hour: 0, minute: 15),
          now: now,
        ),
        isNull,
      );
    });

    test('rejects a past time when there is no arrival yet', () {
      expect(
        VisitScheduleRules.validateDeparture(
          departureDate: today,
          departureTime: const TimeOfDay(hour: 9, minute: 0),
          now: now,
        ),
        'Departure time cannot be in the past.',
      );
      expect(
        VisitScheduleRules.validateDeparture(
          departureDate: today,
          departureTime: const TimeOfDay(hour: 10, minute: 0),
          now: now,
        ),
        isNull,
      );
    });
  });

  test('laterDate never returns a date before today', () {
    expect(VisitScheduleRules.laterDate(today, yesterday), today);
    expect(VisitScheduleRules.laterDate(today, tomorrow), tomorrow);
    expect(VisitScheduleRules.laterDate(today, null), today);
  });
}
