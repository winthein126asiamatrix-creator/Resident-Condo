import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/facilities/data/datasources/facility_remote_data_source.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';

import 'support/facility_test_support.dart';

void main() {
  test('GET /facilities parses the items list', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'items': <Object?>[
            facilityJson(),
            facilityJson(
              id: 'facility-pool',
              name: 'Swimming Pool',
              reservationCount: 0,
            ),
          ],
          'generated_at': '2026-12-23T12:00:00+06:30',
        },
      };
    final source = FacilityRemoteDataSource(service);

    final facilities = await source.getFacilities();

    expect(service.requestedPaths, ['/facilities']);
    expect(service.lastQuery, isNull);
    expect(facilities, hasLength(2));
    expect(facilities.first.id, 'facility-gym');
    expect(facilities.first.name, 'Fitness Centre');
    expect(facilities.first.location, 'Level 3 · Tower A');
    expect(facilities.first.openingHoursDisplay, '6:00 AM – 10:00 PM');
    expect(facilities.first.openingHoursTimezone, 'Asia/Yangon');
    expect(facilities.first.minCapacity, 1);
    expect(facilities.first.maxCapacity, 6);
    expect(facilities.first.status, 'active');
    expect(facilities.first.reservationCount, 2);
    expect(facilities.last.reservationCount, 0);
  });

  test('a facility list response without items is rejected', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'generated_at': '2026-12-23T12:00:00+06:30'},
      };
    final source = FacilityRemoteDataSource(service);

    await expectLater(source.getFacilities(), throwsFormatException);
  });

  test('GET /facilities/{id} parses a single facility', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': facilityJson(id: 'facility-pool', name: 'Swimming Pool'),
      };
    final source = FacilityRemoteDataSource(service);

    final facility = await source.getFacility('facility-pool');

    expect(service.requestedPaths, ['/facilities/facility-pool']);
    expect(facility.id, 'facility-pool');
    expect(facility.name, 'Swimming Pool');
  });

  test('availability always sends date and guest_count', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': availabilityJson(),
      };
    final source = FacilityRemoteDataSource(service);

    final availability = await source.getAvailability(
      'facility-gym',
      date: '2026-12-25',
      guestCount: 3,
    );

    expect(service.requestedPaths, ['/facilities/facility-gym/availability']);
    expect(service.lastQuery, {'date': '2026-12-25', 'guest_count': 3});
    expect(availability.date, '2026-12-24');
    expect(availability.availableStartTimes, hasLength(2));
  });

  test('availability without a date or guest count is rejected locally', () async {
    final service = FakeDioApiService();
    final source = FacilityRemoteDataSource(service);

    await expectLater(
      source.getAvailability('facility-gym', date: '', guestCount: 1),
      throwsArgumentError,
    );
    await expectLater(
      source.getAvailability('facility-gym', date: '2026-12-24', guestCount: 0),
      throwsArgumentError,
    );
    expect(service.requestedPaths, isEmpty);
  });

  test('posts the reservation body to /facility-reservations', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{'success': true, 'data': reservationJson()};
    final source = FacilityRemoteDataSource(service);
    final request = FacilityReservationRequest(
      facilityId: 'facility-gym',
      date: '2026-12-24',
      startAt: '2026-12-24T09:00:00+06:30',
      durationMinutes: 60,
      guestCount: 2,
    );

    final created = await source.createReservation(
      request,
      idempotencyKey: 'key-1',
    );

    expect(service.requestedPaths, ['/facility-reservations']);
    final body = service.postedBodies.single as Map<String, dynamic>;
    expect(body, request.toJson());
    expect(
      body.keys,
      unorderedEquals(<String>[
        'facility_id',
        'date',
        'start_at',
        'duration_minutes',
        'guest_count',
      ]),
    );
    final options = service.capturedOptions.single;
    expect(options?.headers?['Idempotency-Key'], 'key-1');
    expect(created.id, 'RES-100');
  });

  test('GET /facility-reservations/{id} parses the detail', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': reservationJson(
          status: 'approved',
          canCancel: true,
          rejectionReason: null,
        ),
      };
    final source = FacilityRemoteDataSource(service);

    final reservation = await source.getReservation('RES-100');

    expect(service.requestedPaths, ['/facility-reservations/RES-100']);
    expect(reservation.id, 'RES-100');
    expect(reservation.status, 'approved');
    expect(reservation.canCancel, isTrue);
    expect(reservation.facilityName, 'Fitness Centre');
    expect(reservation.facilityImageUrl, isNotNull);
  });

  test('cancel posts to the cancel endpoint and parses the partial body', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'id': 'RES-100',
          'status': 'cancelled',
          'cancelled_at': '2026-12-23T10:00:00+06:30',
        },
      };
    final source = FacilityRemoteDataSource(service);

    final cancellation = await source.cancelReservation('RES-100');

    expect(service.requestedPaths, ['/facility-reservations/RES-100/cancel']);
    expect(cancellation.id, 'RES-100');
    expect(cancellation.status, 'cancelled');
    expect(cancellation.cancelledAt, '2026-12-23T10:00:00+06:30');
  });

  test('a response without data is rejected instead of fabricated', () async {
    final service = FakeDioApiService()
      ..payload = <String, dynamic>{'success': true};
    final source = FacilityRemoteDataSource(service);

    await expectLater(source.getReservation('RES-100'), throwsFormatException);
  });

  test('surfaces API failures to the caller', () async {
    final service = FakeDioApiService()
      ..error = const ApiException('Availability could not be loaded.');
    final source = FacilityRemoteDataSource(service);

    await expectLater(
      source.getAvailability(
        'facility-gym',
        date: '2026-12-24',
        guestCount: 1,
      ),
      throwsA(isA<ApiException>()),
    );
  });
}
