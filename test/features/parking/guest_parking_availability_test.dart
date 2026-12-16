import 'package:flutter_test/flutter_test.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/services/parking_availability_service.dart';

ParkingSpace _space({
  required String id,
  bool isGuestBookable = true,
  ParkingStatus status = ParkingStatus.available,
  bool isActive = true,
}) {
  return ParkingSpace(
    id: id,
    slot: id,
    level: 'L1',
    type: ParkingSpaceType.guest,
    status: status,
    monthlyFee: 0,
    vehicle: '',
    licensePlate: '',
    assignedTo: '',
    isActive: isActive,
    isGuestBookable: isGuestBookable,
  );
}

GuestParkingReservation _reservation({
  required String spotId,
  required DateTime start,
  required DateTime end,
  required GuestParkingReservationStatus status,
  DateTime? checkedInAt,
  DateTime? checkedOutAt,
}) {
  return GuestParkingReservation(
    id: 'reservation-$spotId',
    visitorName: 'Visitor',
    phone: '555',
    vehicleMake: 'Car',
    licensePlate: 'ABC-1',
    spotId: spotId,
    spotLabel: spotId,
    arrivalAt: start,
    expectedDepartureAt: end,
    status: status,
    checkedInAt: checkedInAt,
    checkedOutAt: checkedOutAt,
    createdAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  final service = const ParkingAvailabilityService();

  test('adjacent ranges do not conflict', () {
    final space = _space(id: 's1');
    final block = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.checkedIn,
      checkedInAt: DateTime.utc(2026, 1, 1, 9, 0),
      checkedOutAt: DateTime.utc(2026, 1, 1, 12, 0),
    );
    final result = service.checkAvailability(
      spaces: [space],
      reservations: [block],
      start: DateTime.utc(2026, 1, 1, 12, 0),
      end: DateTime.utc(2026, 1, 1, 14, 0),
    );
    expect(result.single.isAvailable, isTrue);
  });

  test('partial overlap conflicts', () {
    final space = _space(id: 's1');
    final block = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.checkedIn,
      checkedInAt: DateTime.utc(2026, 1, 1, 9, 0),
      checkedOutAt: DateTime.utc(2026, 1, 1, 12, 0),
    );
    final result = service.checkAvailability(
      spaces: [space],
      reservations: [block],
      start: DateTime.utc(2026, 1, 1, 10, 0),
      end: DateTime.utc(2026, 1, 1, 13, 0),
    );
    expect(result.single.isAvailable, isFalse);
  });

  test('complete overlap conflicts', () {
    final space = _space(id: 's1');
    final block = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.checkedIn,
      checkedInAt: DateTime.utc(2026, 1, 1, 9, 0),
      checkedOutAt: DateTime.utc(2026, 1, 1, 12, 0),
    );
    final result = service.checkAvailability(
      spaces: [space],
      reservations: [block],
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 10, 0),
    );
    expect(result.single.isAvailable, isFalse);
  });

  test('reserved reservation blocks overlapping period and beyond expected departure', () {
    final space = _space(id: 's1');
    final reserved = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.reserved,
    );
    // Overlapping the reserved window.
    var result = service.checkAvailability(
      spaces: [space],
      reservations: [reserved],
      start: DateTime.utc(2026, 1, 1, 10, 0),
      end: DateTime.utc(2026, 1, 1, 11, 0),
    );
    expect(result.single.isAvailable, isFalse);

    // After the expected departure the reservation is still unresolved, so
    // the spot stays blocked (no silent auto-release).
    result = service.checkAvailability(
      spaces: [space],
      reservations: [reserved],
      start: DateTime.utc(2026, 1, 1, 13, 0),
      end: DateTime.utc(2026, 1, 1, 15, 0),
    );
    expect(result.single.isAvailable, isFalse);

    // Before the arrival the spot is free.
    result = service.checkAvailability(
      spaces: [space],
      reservations: [reserved],
      start: DateTime.utc(2026, 1, 1, 7, 0),
      end: DateTime.utc(2026, 1, 1, 8, 0),
    );
    expect(result.single.isAvailable, isTrue);
  });

  test('checked-in without check-out blocks past expected departure', () {
    final space = _space(id: 's1');
    final checkedIn = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.checkedIn,
      checkedInAt: DateTime.utc(2026, 1, 1, 9, 10),
    );
    final result = service.checkAvailability(
      spaces: [space],
      reservations: [checkedIn],
      start: DateTime.utc(2026, 1, 1, 12, 15),
      end: DateTime.utc(2026, 1, 1, 14, 0),
    );
    expect(result.single.isAvailable, isFalse);
  });

  test('cancelled and no-show reservations do not block', () {
    final space = _space(id: 's1');
    final cancelled = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.cancelled,
    );
    final noShow = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.noShow,
    );
    final result = service.checkAvailability(
      spaces: [space],
      reservations: [cancelled, noShow],
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 13, 0),
    );
    expect(result.single.isAvailable, isTrue);
  });

  test('blocked and inactive spots are never available', () {
    final blocked = _space(id: 's1', status: ParkingStatus.blocked);
    final inactive = _space(id: 's2', isActive: false);
    final notGuestBookable = _space(id: 's3', isGuestBookable: false);
    final result = service.checkAvailability(
      spaces: [blocked, inactive, notGuestBookable],
      reservations: [],
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 10, 0),
    );
    expect(result[0].isAvailable, isFalse);
    expect(result[0].unavailableReason, 'blocked');
    expect(result[1].isAvailable, isFalse);
    expect(result[1].unavailableReason, 'inactive');
    expect(result[2].isAvailable, isFalse);
    expect(result[2].unavailableReason, 'not guest-bookable');
  });

  test('all spots unavailable when every spot is taken or blocked', () {
    final space = _space(id: 's1');
    final taken = _reservation(
      spotId: 's1',
      start: DateTime.utc(2026, 1, 1, 9, 0),
      end: DateTime.utc(2026, 1, 1, 12, 0),
      status: GuestParkingReservationStatus.checkedIn,
      checkedInAt: DateTime.utc(2026, 1, 1, 9, 0),
    );
    final blocked = _space(id: 's2', status: ParkingStatus.blocked);
    final result = service.checkAvailability(
      spaces: [space, blocked],
      reservations: [taken],
      start: DateTime.utc(2026, 1, 1, 10, 0),
      end: DateTime.utc(2026, 1, 1, 14, 0),
    );
    expect(result.every((entry) => !entry.isAvailable), isTrue);
  });

  test('zero-length range throws', () {
    final space = _space(id: 's1');
    expect(
      () => service.checkAvailability(
        spaces: [space],
        reservations: [],
        start: DateTime.utc(2026, 1, 1, 9, 0),
        end: DateTime.utc(2026, 1, 1, 9, 0),
      ),
      throwsArgumentError,
    );
  });

  test('isSpotAvailableForRange respects guest-bookable and active flags', () {
    final service = const ParkingAvailabilityService();
    final space = _space(id: 's1', isGuestBookable: false);
    expect(
      service.isSpotAvailableForRange(
        space: space,
        reservations: [],
        start: DateTime.utc(2026, 1, 1, 9, 0),
        end: DateTime.utc(2026, 1, 1, 10, 0),
      ),
      isFalse,
    );
  });
}
