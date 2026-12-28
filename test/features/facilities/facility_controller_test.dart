import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';
import 'package:test/features/facilities/domain/entities/facility_availability.dart';
import 'package:test/features/facilities/domain/usecases/facility_usecases.dart';
import 'package:test/features/facilities/presentation/controllers/facility_controller.dart';

import 'support/facility_test_support.dart';

Future<FacilityController> buildController(FakeFacilityRepository repo) async {
  final controller = FacilityController(FacilityUseCases(repo));
  await controller.loadFacilities();
  return controller;
}

void main() {
  test('the first availability request omits date and guest_count', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(availabilityJson()),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    expect(repo.availabilityCalls, hasLength(1));
    expect(repo.availabilityCalls.single.facilityId, 'facility-gym');
    expect(repo.availabilityCalls.single.date, isNull);
    expect(repo.availabilityCalls.single.guestCount, isNull);
    expect(controller.availability.value, isNotNull);
    // The server date becomes the selected date.
    expect(controller.selectedDate.value, '2026-12-24');
  });

  test('later requests send the selected date and guest count', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(
            availabilityJson(windowFrom: '2026-12-24', windowTo: '2026-12-25'),
          ),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);
    await pumpEventQueue();

    controller.selectDate('2026-12-25');
    expect(repo.availabilityCalls.last.date, '2026-12-25');
    expect(repo.availabilityCalls.last.guestCount, 1);
  });

  test('guest counts outside the facility range are rejected', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(availabilityJson()),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    expect(controller.setGuestCount(0), isFalse);
    expect(controller.setGuestCount(99), isFalse);
    expect(repo.availabilityCalls, hasLength(1));

    expect(controller.setGuestCount(2), isTrue);
    expect(repo.availabilityCalls.last.guestCount, 2);

    // Repeating the same guest count is not a new request.
    expect(controller.setGuestCount(2), isTrue);
    expect(repo.availabilityCalls, hasLength(2));
  });

  test('a start time only allows its own durations', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(availabilityJson()),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    controller.selectStartTime('2026-12-24T09:00:00+06:30');
    expect(controller.selectedStartEntry!.allowedDurationsMinutes, [60, 120]);
    expect(controller.selectedStartDurations, [60, 120]);

    controller.selectDuration(45);
    expect(controller.selectedDurationMinutes.value, isNull);

    controller.selectDuration(60);
    expect(controller.selectedDurationMinutes.value, 60);

    // A different start time has different allowed durations only.
    controller.selectStartTime('2026-12-24T14:00:00+06:30');
    expect(controller.selectedStartEntry!.allowedDurationsMinutes, [45]);
    expect(controller.selectedDurationMinutes.value, isNull);
    controller.selectDuration(60);
    expect(controller.selectedDurationMinutes.value, isNull);
    controller.selectDuration(45);
    expect(controller.selectedDurationMinutes.value, 45);
  });

  test(
    'a start time below the guest count capacity is not selectable',
    () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {date, guestCount}) async =>
            parseAvailability(availabilityJson()),
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);

      // Raise the guest count to 3; the 14:00 start allows only 2 guests.
      expect(controller.setGuestCount(3), isTrue);
      await pumpEventQueue();

      controller.selectStartTime('2026-12-24T14:00:00+06:30');
      expect(controller.selectedStartAt.value, isNull);

      controller.selectStartTime('2026-12-24T09:00:00+06:30');
      expect(controller.selectedStartAt.value, '2026-12-24T09:00:00+06:30');
    },
  );

  test(
    'changing the date, guest count or start time clears dependent selections',
    () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {date, guestCount}) async =>
            parseAvailability(
              availabilityJson(
                windowFrom: '2026-12-24',
                windowTo: '2026-12-25',
              ),
            ),
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);

      controller.selectStartTime('2026-12-24T09:00:00+06:30');
      controller.selectDuration(60);
      expect(controller.canSubmitReservation, isTrue);

      controller.setGuestCount(2);
      await pumpEventQueue();
      expect(controller.selectedStartAt.value, isNull);
      expect(controller.selectedDurationMinutes.value, isNull);

      controller.selectStartTime('2026-12-24T09:00:00+06:30');
      controller.selectDuration(60);
      controller.selectDate('2026-12-25');
      expect(controller.selectedStartAt.value, isNull);
      expect(controller.selectedDurationMinutes.value, isNull);
    },
  );

  test(
    'an availability response with no start times is valid but not bookable',
    () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {date, guestCount}) async =>
            parseAvailability(
              availabilityJson(startTimes: <Map<String, dynamic>>[]),
            ),
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);

      expect(controller.availability.value, isNotNull);
      expect(controller.availability.value!.hasAvailableStartTimes, isFalse);
      expect(controller.availabilityError.value, isNull);
      expect(controller.canSubmitReservation, isFalse);
    },
  );

  test('a non-active facility cannot be booked', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(availabilityJson(status: 'closed')),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    expect(controller.availability.value!.isActive, isFalse);
    expect(controller.canSubmitReservation, isFalse);
    expect(await controller.submitReservation(), isNull);
    expect(controller.errorMessage.value, isNotNull);
  });

  test('stale availability responses are ignored', () async {
    final first = Completer<FacilityAvailability>();
    final second = Completer<FacilityAvailability>();
    var call = 0;
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) {
        call++;
        if (call == 1) {
          return first.future;
        }
        return second.future;
      },
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    unawaited(controller.startBooking(facility: facility));

    controller.selectDate('2026-12-25');
    expect(repo.availabilityCalls, hasLength(2));
    expect(repo.availabilityCalls.last.date, '2026-12-25');

    second.complete(
      parseAvailability(
        availabilityJson(
          date: '2026-12-25',
          windowFrom: '2026-12-24',
          windowTo: '2026-12-25',
        ),
      ),
    );
    await pumpEventQueue();
    expect(controller.availability.value!.date, '2026-12-25');

    // The first response arrives later and must not overwrite the newer one.
    first.complete(parseAvailability(availabilityJson()));
    await pumpEventQueue();
    expect(controller.availability.value!.date, '2026-12-25');
    expect(controller.selectedDate.value, '2026-12-25');
  });

  test('availability errors surface and retry succeeds', () async {
    var failFirst = true;
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async {
        if (failFirst) {
          failFirst = false;
          throw const ApiException('Unable to load availability.');
        }
        return parseAvailability(availabilityJson());
      },
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    expect(controller.availability.value, isNull);
    expect(controller.availabilityError.value, 'Unable to load availability.');
    expect(controller.isAvailabilityLoading.value, isFalse);

    await controller.retryAvailability();
    expect(repo.availabilityCalls, hasLength(2));
    expect(controller.availability.value, isNotNull);
    expect(controller.availabilityError.value, isNull);
  });

  test('submitting sends the selected booking values', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {date, guestCount}) async =>
          parseAvailability(availabilityJson()),
      createHandler: (request) async =>
          FacilityReservation.fromJson(reservationJson()),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    controller.selectStartTime('2026-12-24T09:00:00+06:30');
    controller.selectDuration(60);
    expect(controller.canSubmitReservation, isTrue);

    final created = await controller.submitReservation();
    expect(created, isNotNull);
    expect(repo.createCalls, hasLength(1));
    final request = repo.createCalls.single;
    expect(request.facilityId, 'facility-gym');
    expect(request.date, '2026-12-24');
    expect(request.startAt, '2026-12-24T09:00:00+06:30');
    expect(request.durationMinutes, 60);
    expect(request.guestCount, 1);
    expect(request.toJson(), <String, dynamic>{
      'facility_id': 'facility-gym',
      'date': '2026-12-24',
      'start_at': '2026-12-24T09:00:00+06:30',
      'duration_minutes': 60,
      'guest_count': 1,
    });
    expect(repo.idempotencyKeys, hasLength(1));
    expect(controller.bookingSuccess.value, isNotNull);
  });
}
