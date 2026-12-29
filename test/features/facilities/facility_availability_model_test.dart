import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/utils/app_timezone.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';
import 'package:test/features/facilities/domain/entities/facility_availability.dart';
import 'package:test/features/facilities/domain/entities/facility_reservation_status.dart';

import 'support/facility_test_support.dart';

void main() {
  test('parses the full availability response', () {
    final availability = parseAvailability(
      availabilityJson(
        status: 'active',
        minCapacity: 2,
        maxCapacity: 8,
        generatedAt: '2026-12-23T12:00:00+06:30',
      ),
    );

    expect(availability.facilityId, 'facility-gym');
    expect(availability.date, '2026-12-24');
    expect(availability.timezone, 'Asia/Yangon');
    expect(availability.status, 'active');
    expect(availability.minCapacity, 2);
    expect(availability.maxCapacity, 8);
    expect(availability.isActive, isTrue);
    expect(availability.generatedAt, '2026-12-23T12:00:00+06:30');
    expect(availability.bookingWindow.from, '2026-12-24');
    expect(availability.bookingWindow.to, '2026-12-24');
    expect(availability.openingPeriods, hasLength(1));
    expect(
      availability.openingPeriods.first.startAt,
      '2026-12-24T06:00:00+06:30',
    );
    expect(availability.unavailablePeriods, hasLength(1));
    expect(availability.unavailablePeriods.first.reason, 'Maintenance');
    expect(availability.availableStartTimes, hasLength(2));

    final morning = availability.startTimeAt('2026-12-24T09:00:00+06:30');
    expect(morning, isNotNull);
    expect(morning!.allowedDurationsMinutes, [60, 120]);
    expect(morning.maxAvailableGuests, 4);

    final afternoon = availability.startTimeAt('2026-12-24T14:00:00+06:30');
    expect(afternoon!.allowedDurationsMinutes, [45]);
    expect(afternoon.maxAvailableGuests, 2);

    expect(availability.startTimeAt('2026-12-24T10:00:00+06:30'), isNull);
    expect(availability.hasAvailableStartTimes, isTrue);
  });

  test('throws when required top level fields are missing', () {
    final json = availabilityJson();
    for (final key in <String>[
      'facility_id',
      'date',
      'timezone',
      'status',
      'min_capacity',
      'max_capacity',
      'booking_window',
    ]) {
      final broken = Map<String, dynamic>.from(json)..remove(key);
      expect(
        () => parseAvailability(broken),
        throwsFormatException,
        reason: 'missing $key',
      );
    }
  });

  test('throws when the date or capacities are invalid', () {
    final badDate = Map<String, dynamic>.from(availabilityJson())
      ..['date'] = '24/12/2026';
    expect(() => parseAvailability(badDate), throwsFormatException);

    final reversed = Map<String, dynamic>.from(availabilityJson())
      ..['max_capacity'] = 0;
    expect(() => parseAvailability(reversed), throwsFormatException);

    final badWindow = Map<String, dynamic>.from(availabilityJson())
      ..['booking_window'] = <String, dynamic>{'from': '2026-12-24'};
    expect(() => parseAvailability(badWindow), throwsFormatException);
  });

  test('ignores malformed nested entries instead of guessing values', () {
    final json = availabilityJson(
      openingPeriods: <Object?>[
        <String, dynamic>{'start_at': '2026-12-24T06:00:00+06:30'},
        'not a map',
      ],
      unavailablePeriods: <Object?>[
        <String, dynamic>{'end_at': 'x'},
        null,
      ],
      startTimes: <Object?>[
        'not a map',
        <String, dynamic>{'start_at': '2026-12-24T09:00:00+06:30'},
        <String, dynamic>{
          'start_at': '2026-12-24T10:00:00+06:30',
          'allowed_durations_minutes': <int>[],
          'max_available_guests': 4,
        },
        <String, dynamic>{
          'start_at': '2026-12-24T11:00:00+06:30',
          'allowed_durations_minutes': <int>[60],
          'max_available_guests': null,
        },
      ],
    );

    final availability = parseAvailability(json);
    expect(availability.openingPeriods, isEmpty);
    expect(availability.unavailablePeriods, isEmpty);
    expect(availability.availableStartTimes, isEmpty);
    expect(availability.hasAvailableStartTimes, isFalse);
  });

  test('only an explicitly active facility may be booked', () {
    final availability = parseAvailability(
      availabilityJson(status: 'closed', minCapacity: 1, maxCapacity: 4),
    );
    expect(availability.isActive, isFalse);
    expect(availability.isValidGuestCount(1), isTrue);
    expect(availability.isValidGuestCount(0), isFalse);
    expect(availability.isValidGuestCount(5), isFalse);
  });

  test('the booking window comes from the server', () {
    final availability = parseAvailability(
      availabilityJson(windowFrom: '2026-12-24', windowTo: '2026-12-26'),
    );
    expect(availability.bookingWindow.dates, [
      '2026-12-24',
      '2026-12-25',
      '2026-12-26',
    ]);
    expect(availability.bookingWindow.contains('2026-12-25'), isTrue);
    expect(availability.bookingWindow.contains('2026-12-27'), isFalse);
    expect(availability.bookingWindow.contains('2026-12/25'), isFalse);
  });

  test('parses a reservation response with the booking fields', () {
    final reservation = FacilityReservation.fromJson(
      reservationJson(durationMinutes: 45, guestCount: 3, status: 'pending'),
    );

    expect(reservation.id, 'RES-100');
    expect(reservation.facilityId, 'facility-gym');
    expect(reservation.facilityName, 'Fitness Centre');
    expect(reservation.date, '2026-12-24');
    expect(reservation.startAt, '2026-12-24T09:00:00+06:30');
    expect(reservation.endAt, '2026-12-24T09:45:00+06:30');
    expect(reservation.durationMinutes, 45);
    expect(reservation.guestCount, 3);
    expect(reservation.timezone, 'Asia/Yangon');
    expect(reservation.status, 'pending');
    expect(reservation.createdAt, '2026-12-23T09:00:00+06:30');
    expect(reservation.durationLabel, '45 minutes');
  });

  test('a reservation response without required fields is rejected', () {
    final json = reservationJson();
    for (final key in <String>[
      'id',
      'facility',
      'date',
      'start_at',
      'end_at',
      'timezone',
      'status',
      'duration_minutes',
      'guest_count',
      'created_at',
    ]) {
      final broken = Map<String, dynamic>.from(json)..remove(key);
      expect(
        () => FacilityReservation.fromJson(broken),
        throwsFormatException,
        reason: 'missing $key',
      );
    }
  });

  test('parses facility API fields and round-trips to JSON', () {
    final facility = Facility.fromJson(facilityJson());

    expect(facility.id, 'facility-gym');
    expect(facility.name, 'Fitness Centre');
    expect(facility.imageUrl, 'https://example.test/facilities/gym.jpg');
    expect(facility.location, 'Level 3 · Tower A');
    expect(facility.description, 'A bright, fully equipped fitness centre.');
    expect(facility.rules, 'Please wear indoor shoes.');
    expect(facility.openingHoursDisplay, '6:00 AM – 10:00 PM');
    expect(facility.openingHoursTimezone, 'Asia/Yangon');
    expect(facility.minCapacity, 1);
    expect(facility.maxCapacity, 6);
    expect(facility.status, 'active');
    expect(facility.isActive, isTrue);
    expect(facility.reservationCount, 2);
    expect(facility.capacityLabel, '1–6 guests');
    expect(facility.timeZone, 'Asia/Yangon');

    final roundTripped = Facility.fromJson(facility.toJson());
    expect(roundTripped.toJson(), facility.toJson());
  });

  test('a facility without required fields is rejected', () {
    for (final key in <String>[
      'id',
      'name',
      'min_capacity',
      'max_capacity',
    ]) {
      final broken = facilityJson()..remove(key);
      expect(
        () => Facility.fromJson(broken),
        throwsFormatException,
        reason: 'missing $key',
      );
    }
  });

  test('approved and confirmed wire statuses map to Approved', () {
    expect(
      FacilityReservationStatus.fromLabel('approved'),
      FacilityReservationStatus.approved,
    );
    expect(
      FacilityReservationStatus.fromLabel('confirmed'),
      FacilityReservationStatus.approved,
    );
  });

  test('reservation detail fields can_cancel and rejection reason are parsed', () {
    final reservation = FacilityReservation.fromJson(
      reservationJson(
        status: 'rejected',
        canCancel: false,
        rejectionReason: 'Maintenance closure',
        cancelledAt: '2026-12-23T10:00:00+06:30',
      ),
    );

    expect(reservation.rejectionReason, 'Maintenance closure');
    expect(reservation.canCancel, isFalse);
    expect(reservation.cancelledAt, '2026-12-23T10:00:00+06:30');
    expect(reservation.facilityImageUrl, isNotNull);
    expect(reservation.facilityLocation, 'Level 3 · Tower A');
    expect(reservation.facilityOpeningHours, '6:00 AM – 10:00 PM');
    expect(reservation.facilityMinCapacity, 1);
    expect(reservation.facilityMaxCapacity, 6);
  });

  test('display formatting converts the same instant once into the facility zone', () {
    // 09:00 in Asia/Yangon is 02:30 UTC. Both strings are the same instant.
    final localOffset = FacilityInstantLabel.timeLabel(
      '2026-12-24T09:00:00+06:30',
      timeZone: 'Asia/Yangon',
    );
    final utc = FacilityInstantLabel.timeLabel(
      '2026-12-24T02:30:00Z',
      timeZone: 'Asia/Yangon',
    );
    expect(localOffset, '9:00 AM');
    expect(utc, '9:00 AM');

    expect(
      FacilityInstantLabel.rangeLabel(
        '2026-12-24T09:00:00+06:30',
        '2026-12-24T10:00:00+06:30',
        timeZone: 'Asia/Yangon',
      ),
      '9:00 AM – 10:00 AM',
    );
    expect(
      FacilityInstantLabel.rangeLabel(
        '2026-12-24T02:30:00Z',
        '2026-12-24T03:30:00Z',
        timeZone: 'Asia/Yangon',
      ),
      '9:00 AM – 10:00 AM',
    );
    expect(
      FacilityInstantLabel.dateTimeLabel(
        '2026-12-23T17:30:00Z',
        timeZone: 'Asia/Yangon',
      ),
      'Dec 24, 2026 · 12:00 AM',
    );
  });

  test('todayDateInZone uses the facility calendar date, not UTC', () {
    final instant = DateTime.utc(2026, 12, 24, 18, 0);
    expect(AppTimezone.todayDateInZone('Asia/Yangon', now: instant), '2026-12-25');
    expect(AppTimezone.todayDateInZone('UTC', now: instant), '2026-12-24');
  });
}
