import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';
import 'package:test/features/facilities/domain/entities/facility_availability.dart';
import 'package:test/features/facilities/domain/repositories/facility_repository.dart';
import 'package:test/features/facilities/domain/usecases/facility_usecases.dart';
import 'package:test/features/facilities/presentation/controllers/facility_controller.dart';

import 'support/facility_test_support.dart';

Future<FacilityController> buildController(FakeFacilityRepository repo) async {
  final controller = FacilityController(FacilityUseCases(repo));
  await controller.loadFacilities();
  return controller;
}

Future<FacilityAvailability> defaultAvailability(
  String facilityId, {
  required String date,
  required int guestCount,
  String status = 'active',
}) async {
  return parseAvailability(
    availabilityJson(
      facilityId: facilityId,
      date: date,
      windowFrom: date,
      windowTo: dateOffset(date, 1),
      status: status,
    ),
  );
}

void main() {
  test('the first availability request sends today and the minimum guests',
      () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(facilityId, date: date, guestCount: guestCount),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    final today = facilityToday();
    expect(repo.availabilityCalls, hasLength(1));
    expect(repo.availabilityCalls.single.facilityId, 'facility-gym');
    expect(repo.availabilityCalls.single.date, today);
    expect(repo.availabilityCalls.single.guestCount, 1);
    expect(controller.availability.value, isNotNull);
    expect(controller.selectedDate.value, today);
  });

  test('later requests send the selected date and guest count', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(facilityId, date: date, guestCount: guestCount),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);
    await pumpEventQueue();

    final tomorrow = dateOffset(facilityToday(), 1);
    controller.selectDate(tomorrow);
    await pumpEventQueue();
    expect(repo.availabilityCalls.last.date, tomorrow);
    expect(repo.availabilityCalls.last.guestCount, 1);
  });

  test('guest counts outside the facility range are rejected', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(facilityId, date: date, guestCount: guestCount),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);

    expect(controller.setGuestCount(0), isFalse);
    expect(controller.setGuestCount(99), isFalse);
    expect(repo.availabilityCalls, hasLength(1));

    expect(controller.setGuestCount(2), isTrue);
    await pumpEventQueue();
    expect(repo.availabilityCalls.last.guestCount, 2);

    // Repeating the same guest count is not a new request.
    expect(controller.setGuestCount(2), isTrue);
    await pumpEventQueue();
    expect(repo.availabilityCalls, hasLength(2));
  });

  test('a start time only allows its own durations', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(facilityId, date: date, guestCount: guestCount),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);
    final date = controller.selectedDate.value!;

    controller.selectStartTime(instantAt(date, 9, 0));
    expect(controller.selectedStartEntry!.allowedDurationsMinutes, [60, 120]);
    expect(controller.selectedStartDurations, [60, 120]);

    controller.selectDuration(45);
    expect(controller.selectedDurationMinutes.value, isNull);

    controller.selectDuration(60);
    expect(controller.selectedDurationMinutes.value, 60);

    // A different start time has different allowed durations only.
    controller.selectStartTime(instantAt(date, 14, 0));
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
        availabilityHandler: (facilityId, {required date, required guestCount}) =>
            defaultAvailability(facilityId, date: date, guestCount: guestCount),
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);
      final date = controller.selectedDate.value!;

      // Raise the guest count to 3; the 14:00 start allows only 2 guests.
      expect(controller.setGuestCount(3), isTrue);
      await pumpEventQueue();

      controller.selectStartTime(instantAt(date, 14, 0));
      expect(controller.selectedStartAt.value, isNull);

      controller.selectStartTime(instantAt(date, 9, 0));
      expect(controller.selectedStartAt.value, instantAt(date, 9, 0));
    },
  );

  test(
    'changing the date, guest count or start time clears dependent selections',
    () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {required date, required guestCount}) =>
            defaultAvailability(facilityId, date: date, guestCount: guestCount),
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);
      final date = controller.selectedDate.value!;

      controller.selectStartTime(instantAt(date, 9, 0));
      controller.selectDuration(60);
      expect(controller.canSubmitReservation, isTrue);

      controller.setGuestCount(2);
      await pumpEventQueue();
      expect(controller.selectedStartAt.value, isNull);
      expect(controller.selectedDurationMinutes.value, isNull);

      controller.selectStartTime(instantAt(date, 9, 0));
      controller.selectDuration(60);
      controller.selectDate(dateOffset(date, 1));
      await pumpEventQueue();
      expect(controller.selectedStartAt.value, isNull);
      expect(controller.selectedDurationMinutes.value, isNull);
    },
  );

  test(
    'an availability response with no start times is valid but not bookable',
    () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {required date, required guestCount}) async =>
            parseAvailability(
              availabilityJson(
                date: date,
                windowFrom: date,
                windowTo: date,
                startTimes: <Map<String, dynamic>>[],
              ),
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
      facilities: [sampleFacility(status: 'closed')],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(
            facilityId,
            date: date,
            guestCount: guestCount,
            status: 'closed',
          ),
    );
    final controller = await buildController(repo);
    final facility = repo.facilities.single;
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
      availabilityHandler: (facilityId, {required date, required guestCount}) {
        call++;
        if (call == 1) {
          return first.future;
        }
        return second.future;
      },
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    final today = facilityToday();
    final tomorrow = dateOffset(today, 1);
    controller.selectFacility(facility);
    unawaited(controller.startBooking(facility: facility));

    controller.selectDate(tomorrow);
    expect(repo.availabilityCalls, hasLength(2));
    expect(repo.availabilityCalls.last.date, tomorrow);

    second.complete(
      parseAvailability(
        availabilityJson(
          date: tomorrow,
          windowFrom: today,
          windowTo: tomorrow,
        ),
      ),
    );
    await pumpEventQueue();
    expect(controller.availability.value!.date, tomorrow);

    // The first response arrives later and must not overwrite the newer one.
    first.complete(parseAvailability(availabilityJson(date: today)));
    await pumpEventQueue();
    expect(controller.availability.value!.date, tomorrow);
    expect(controller.selectedDate.value, tomorrow);
  });

  test('availability errors surface and retry succeeds', () async {
    var failFirst = true;
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) async {
        if (failFirst) {
          failFirst = false;
          throw const ApiException('Unable to load availability.');
        }
        return defaultAvailability(
          facilityId,
          date: date,
          guestCount: guestCount,
        );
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

  test('submitting revalidates and sends the selected booking values', () async {
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      availabilityHandler: (facilityId, {required date, required guestCount}) =>
          defaultAvailability(facilityId, date: date, guestCount: guestCount),
      createHandler: (request) async => FacilityReservation.fromJson(
        reservationJson(
          date: request.date,
          startAt: request.startAt,
          durationMinutes: request.durationMinutes,
          guestCount: request.guestCount,
          canCancel: true,
        ),
      ),
    );
    final controller = await buildController(repo);
    final facility = sampleFacility();
    controller.selectFacility(facility);
    await controller.startBooking(facility: facility);
    final date = controller.selectedDate.value!;

    controller.selectStartTime(instantAt(date, 9, 0));
    controller.selectDuration(60);
    expect(controller.canSubmitReservation, isTrue);

    final created = await controller.submitReservation();
    expect(created, isNotNull);
    // startBooking plus the pre-submit revalidation.
    expect(repo.availabilityCalls, hasLength(2));
    expect(repo.createCalls, hasLength(1));
    final request = repo.createCalls.single;
    expect(request.facilityId, 'facility-gym');
    expect(request.date, date);
    expect(request.startAt, instantAt(date, 9, 0));
    expect(request.durationMinutes, 60);
    expect(request.guestCount, 1);
    expect(request.toJson(), <String, dynamic>{
      'facility_id': 'facility-gym',
      'date': date,
      'start_at': instantAt(date, 9, 0),
      'duration_minutes': 60,
      'guest_count': 1,
    });
    expect(repo.idempotencyKeys, hasLength(1));
    expect(repo.idempotencyKeys.single, isNotEmpty);
    expect(controller.bookingSuccess.value, isNotNull);
    expect(controller.reservations, hasLength(1));
  });

  test('cached facilities are shown with a cached notice when the API fails',
      () async {
    final cached = sampleFacility(name: 'Cached Gym', reservationCount: 3);
    final repo = FakeFacilityRepository(
      cachedFacilities: [cached],
      facilitiesError: const ApiException(
        'No connection.',
        kind: ApiFailureKind.network,
      ),
    );
    final controller = await buildController(repo);

    expect(controller.isLoading.value, isFalse);
    expect(controller.facilities, hasLength(1));
    expect(controller.facilities.single.name, 'Cached Gym');
    expect(controller.isShowingCachedData.value, isTrue);
    expect(controller.errorMessage.value, isNull);
    expect(controller.totalReservationCount, 3);
  });

  test('a failed API call without cache shows an error, never demo data',
      () async {
    final repo = FakeFacilityRepository(
      facilitiesError: const ApiException(
        'No connection.',
        kind: ApiFailureKind.network,
      ),
    );
    final controller = await buildController(repo);

    expect(controller.facilities, isEmpty);
    expect(controller.isShowingCachedData.value, isFalse);
    expect(controller.errorMessage.value, 'No connection.');
  });

  test('facility detail is fetched and updates the loaded record', () async {
    final updated = sampleFacility(name: 'Renovated Gym', reservationCount: 7);
    final repo = FakeFacilityRepository(
      facilities: [sampleFacility()],
      getFacilityHandler: (id) async => updated,
    );
    final controller = await buildController(repo);

    final loaded = await controller.loadFacilityDetail('facility-gym');

    expect(loaded?.name, 'Renovated Gym');
    expect(controller.facilities.single.name, 'Renovated Gym');
    expect(controller.facilityDetailError.value, isNull);
    expect(controller.totalReservationCount, 7);
  });

  test(
    'idempotency key is reused for retries of the same payload and changes for a new payload',
    () async {
      var createAttempts = 0;
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {required date, required guestCount}) =>
            defaultAvailability(facilityId, date: date, guestCount: guestCount),
        createHandler: (request) async {
          createAttempts++;
          if (createAttempts <= 2) {
            throw const ApiException(
              'Network unavailable.',
              kind: ApiFailureKind.network,
            );
          }
          return FacilityReservation.fromJson(
            reservationJson(
              date: request.date,
              startAt: request.startAt,
              durationMinutes: request.durationMinutes,
              guestCount: request.guestCount,
            ),
          );
        },
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);
      final date = controller.selectedDate.value!;

      controller.selectStartTime(instantAt(date, 9, 0));
      controller.selectDuration(60);

      expect(await controller.submitReservation(), isNull);
      expect(controller.errorMessage.value, 'Network unavailable.');
      // A network failure keeps the chosen slot so the resident can retry.
      expect(controller.selectedStartAt.value, instantAt(date, 9, 0));
      expect(controller.selectedDurationMinutes.value, 60);
      expect(await controller.submitReservation(), isNull);
      expect(repo.idempotencyKeys, hasLength(2));
      expect(repo.idempotencyKeys[0], repo.idempotencyKeys[1]);

      // Changing the payload must never reuse the previous key.
      controller.selectDuration(120);
      final created = await controller.submitReservation();
      expect(created, isNotNull);
      expect(repo.idempotencyKeys, hasLength(3));
      expect(repo.idempotencyKeys[2], isNot(repo.idempotencyKeys[0]));
    },
  );

  for (final statusCode in <int>[409, 422]) {
    test('$statusCode keeps date and guests, clears slot and refreshes', () async {
      final repo = FakeFacilityRepository(
        facilities: [sampleFacility()],
        availabilityHandler: (facilityId, {required date, required guestCount}) =>
            defaultAvailability(facilityId, date: date, guestCount: guestCount),
        createHandler: (request) async {
          throw ApiException(
            'That start time is no longer available.',
            statusCode: statusCode,
          );
        },
      );
      final controller = await buildController(repo);
      final facility = sampleFacility();
      controller.selectFacility(facility);
      await controller.startBooking(facility: facility);
      final date = controller.selectedDate.value!;

      controller.setGuestCount(2);
      await pumpEventQueue();
      controller.selectStartTime(instantAt(date, 9, 0));
      controller.selectDuration(60);

      final created = await controller.submitReservation();
      expect(created, isNull);
      expect(
        controller.errorMessage.value,
        'That start time is no longer available.',
      );
      // Date and guest count are preserved; only the invalid slot is cleared.
      expect(controller.selectedDate.value, date);
      expect(controller.selectedGuestCount.value, 2);
      expect(controller.selectedStartAt.value, isNull);
      expect(controller.selectedDurationMinutes.value, isNull);
      // initial + guest change + pre-submit check + conflict refresh
      expect(repo.availabilityCalls, hasLength(4));
      expect(repo.availabilityCalls.last.date, date);
      expect(repo.availabilityCalls.last.guestCount, 2);
      expect(controller.availability.value, isNotNull);
    });
  }

  test('reservation refresh uses cached records and flags a failed refresh',
      () async {
    final cached = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', canCancel: true),
    );
    final refreshed = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', status: 'approved', canCancel: true),
    );
    final repo = FakeFacilityRepository(
      cachedReservations: [cached],
      refreshHandler: () async => FacilityReservationRefreshResult(
        reservations: [refreshed],
        warning: 'Unable to refresh reservation details.',
      ),
    );
    final controller = await buildController(repo);

    await controller.loadReservations();

    expect(controller.reservations, hasLength(1));
    expect(controller.reservations.single.status, 'approved');
    expect(controller.isShowingCachedReservations.value, isTrue);
    expect(controller.reservationsError.value, isNull);
  });

  test('reservation refresh failure keeps cached reservations with notice',
      () async {
    final cached = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', canCancel: true),
    );
    final repo = FakeFacilityRepository(
      cachedReservations: [cached],
      refreshError: const ApiException(
        'No connection.',
        kind: ApiFailureKind.network,
      ),
    );
    final controller = await buildController(repo);

    await controller.loadReservations();

    expect(controller.reservations, hasLength(1));
    expect(controller.reservations.single.id, 'RES-1');
    expect(controller.isShowingCachedReservations.value, isTrue);
    expect(controller.reservationsError.value, isNull);
  });

  test('cancelling merges the API result into the known reservation', () async {
    final active = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', canCancel: true),
    );
    final cancelled = FacilityReservation.fromJson(
      reservationJson(
        id: 'RES-1',
        status: 'cancelled',
        canCancel: false,
        cancelledAt: '2026-12-23T10:00:00+06:30',
      ),
    );
    final repo = FakeFacilityRepository(
      reservations: [active],
      cancelHandler: (reservation) async => cancelled,
    );
    final controller = await buildController(repo);
    await controller.loadReservations();

    final updated = await controller.cancelReservation(active);

    expect(updated, isNotNull);
    expect(updated!.status, 'cancelled');
    expect(updated.facilityName, active.facilityName);
    expect(controller.reservations.single.status, 'cancelled');
    expect(controller.reservations.single.cancelledAt,
        '2026-12-23T10:00:00+06:30');
    expect(repo.cancelCalls, hasLength(1));
    expect(controller.cancelError.value, isNull);
    expect(controller.isCancelling.value, isFalse);
  });

  test('a failed cancellation surfaces the error and keeps the record', () async {
    final active = FacilityReservation.fromJson(
      reservationJson(id: 'RES-1', canCancel: true),
    );
    final repo = FakeFacilityRepository(
      reservations: [active],
      cancelHandler: (reservation) async {
        throw const ApiException(
          'This reservation can no longer be cancelled.',
          code: 'NOT_CANCELLABLE',
          statusCode: 409,
        );
      },
    );
    final controller = await buildController(repo);
    await controller.loadReservations();

    final updated = await controller.cancelReservation(active);

    expect(updated, isNull);
    expect(
      controller.cancelError.value,
      'This reservation can no longer be cancelled.',
    );
    expect(controller.reservations.single.status, 'pending');
    expect(controller.isCancelling.value, isFalse);
  });

  test('summary count sums only API reservation_count values', () async {
    final repo = FakeFacilityRepository(
      facilities: [
        sampleFacility(reservationCount: 2),
        sampleFacility(id: 'facility-pool', reservationCount: 5),
        sampleFacility(id: 'facility-room', reservationCount: null),
      ],
    );
    final controller = await buildController(repo);

    expect(controller.totalReservationCount, 7);
  });
}
