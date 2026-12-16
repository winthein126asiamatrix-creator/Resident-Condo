import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/entities/parking_summary.dart';

const MyParkingAllocation allocation = MyParkingAllocation(
  id: 3,
  slot: 'B1-A-012',
  free: true,
  permanent: true,
);

ParkingSlotRequest slotRequest(ParkingSlotRequestStatus status) {
  return ParkingSlotRequest(
    id: 'PSR-${status.name}',
    requestedSlots: 1,
    requestDate: DateTime(2026, 9, 20),
    preferredStartDate: DateTime(2026, 10, 1),
    reason: '',
    status: status,
    parkingType: ParkingType.assigned,
  );
}

GuestParkingReservation guestReservation(GuestParkingReservationStatus status) {
  return GuestParkingReservation(
    id: 'guest-${status.name}',
    visitorName: 'Visitor',
    phone: '555',
    vehicleMake: 'Car',
    licensePlate: 'ABC-1',
    spotId: 'space-b2-126',
    spotLabel: 'B2-126',
    arrivalAt: DateTime.utc(2026, 9, 25, 9),
    expectedDepartureAt: DateTime.utc(2026, 9, 25, 12),
    status: status,
    createdAt: DateTime.utc(2026, 9, 24),
  );
}

void main() {
  test('summarises allocations, requests and reservations', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [allocation, allocation],
      slotRequests: [
        slotRequest(ParkingSlotRequestStatus.pending),
        slotRequest(ParkingSlotRequestStatus.approved),
        slotRequest(ParkingSlotRequestStatus.rejected),
      ],
      guestReservations: [
        guestReservation(GuestParkingReservationStatus.reserved),
        guestReservation(GuestParkingReservationStatus.checkedIn),
        guestReservation(GuestParkingReservationStatus.cancelled),
      ],
    );

    expect(summary.assignedSpaces, 2);
    expect(summary.slotRequests, 3);
    expect(summary.pendingSlotRequests, 1);
    expect(summary.guestReservations, 3);
    // Reserved + checked in are active; cancelled is resolved.
    expect(summary.activeGuestReservations, 2);
    expect(summary.isDemoData, isTrue);
  });

  test('no allocations counts as zero spaces', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [],
      slotRequests: const [],
      guestReservations: const [],
    );

    expect(summary.assignedSpaces, 0);
    expect(summary.slotRequests, 0);
    expect(summary.pendingSlotRequests, 0);
    expect(summary.guestReservations, 0);
    expect(summary.activeGuestReservations, 0);
  });

  test('backend-backed summaries can clear the demo flag', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [allocation],
      slotRequests: const [],
      guestReservations: const [],
      isDemoData: false,
    );

    expect(summary.isDemoData, isFalse);
  });
}
