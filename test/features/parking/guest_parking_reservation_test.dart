import 'package:flutter_test/flutter_test.dart';
import 'package:test/core/errors/app_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';

void main() {
  GuestParkingReservation buildRequest({
    required String spotId,
    required DateTime arrival,
    required DateTime departure,
    String? vehicleColour,
  }) {
    return GuestParkingReservation(
      id: 'request',
      visitorName: 'Test Visitor',
      phone: '555',
      vehicleMake: 'Test Car',
      vehicleColour: vehicleColour,
      licensePlate: 'TEST-001',
      spotId: spotId,
      spotLabel: spotId,
      arrivalAt: arrival,
      expectedDepartureAt: departure,
      status: GuestParkingReservationStatus.reserved,
      createdAt: DateTime.utc(2026, 1, 1),
    );
  }

  test('availability for a range exposes only the free guest spot', () async {
    final dataSource = ParkingLocalDataSource();
    final entries = await dataSource.getAvailabilityForRange(
      start: DateTime.utc(2026, 9, 26, 10, 0),
      end: DateTime.utc(2026, 9, 26, 14, 0),
    );
    final byId = {for (final entry in entries) entry.space.id: entry};
    expect(byId['space-b2-126']!.isAvailable, isTrue);
    expect(byId['space-b2-127']!.isAvailable, isFalse);
  });

  test(
    'creating a reservation for an available spot and range works',
    () async {
      final dataSource = ParkingLocalDataSource();
      final created = await dataSource.createGuestParkingReservation(
        buildRequest(
          spotId: 'space-b2-126',
          arrival: DateTime.utc(2026, 9, 26, 10, 0),
          departure: DateTime.utc(2026, 9, 26, 12, 0),
          vehicleColour: 'Red',
        ),
      );
      expect(created.status, GuestParkingReservationStatus.reserved);
      expect(created.spotLabel, 'B2-126');
      expect(created.vehicleColour, 'Red');
    },
  );

  test('overlapping the same spot and range is rejected', () async {
    final dataSource = ParkingLocalDataSource();
    await dataSource.createGuestParkingReservation(
      buildRequest(
        spotId: 'space-b2-126',
        arrival: DateTime.utc(2026, 9, 27, 10, 0),
        departure: DateTime.utc(2026, 9, 27, 12, 0),
      ),
    );
    expect(
      () => dataSource.createGuestParkingReservation(
        buildRequest(
          spotId: 'space-b2-126',
          arrival: DateTime.utc(2026, 9, 27, 11, 0),
          departure: DateTime.utc(2026, 9, 27, 13, 0),
        ),
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('duplicate reservation for the same window is rejected', () async {
    final dataSource = ParkingLocalDataSource();
    final request = buildRequest(
      spotId: 'space-b2-126',
      arrival: DateTime.utc(2026, 9, 28, 10, 0),
      departure: DateTime.utc(2026, 9, 28, 12, 0),
    );
    await dataSource.createGuestParkingReservation(request);
    expect(
      () => dataSource.createGuestParkingReservation(request),
      throwsA(isA<AppException>()),
    );
  });

  test(
    'cancelling a reserved reservation works, cancelling again does not',
    () async {
      final dataSource = ParkingLocalDataSource();
      final created = await dataSource.createGuestParkingReservation(
        buildRequest(
          spotId: 'space-b2-126',
          arrival: DateTime.utc(2026, 9, 29, 10, 0),
          departure: DateTime.utc(2026, 9, 29, 12, 0),
        ),
      );
      final cancelled = await dataSource.cancelGuestParkingReservation(
        created.id,
      );
      expect(cancelled!.status, GuestParkingReservationStatus.cancelled);

      expect(
        () => dataSource.cancelGuestParkingReservation(created.id),
        throwsA(isA<AppException>()),
      );
    },
  );
}
