import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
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

GuestParkingRequestSummary guestRequest(String state) {
  return GuestParkingRequestSummary(
    id: 21,
    name: 'Guest Parking',
    stateValue: state,
    visitorName: 'Visitor',
    plateNumber: 'ABC-1',
    tower: 'Tower A',
    slot: 'P-01',
    canCancel: true,
  );
}

void main() {
  test('summarises allocations, slot requests and guest requests', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [allocation, allocation],
      slotRequests: [
        slotRequest(ParkingSlotRequestStatus.pending),
        slotRequest(ParkingSlotRequestStatus.approved),
        slotRequest(ParkingSlotRequestStatus.rejected),
      ],
      guestRequests: [
        guestRequest('confirm'),
        guestRequest('pending'),
        guestRequest('cancel'),
      ],
    );

    expect(summary.assignedSpaces, 2);
    expect(summary.slotRequests, 3);
    expect(summary.pendingSlotRequests, 1);
    expect(summary.guestReservations, 3);
    // Pending + confirmed are active; cancelled is not.
    expect(summary.activeGuestReservations, 2);
    expect(summary.isDemoData, isTrue);
  });

  test('the server total wins over the loaded page', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [],
      slotRequests: const [],
      guestRequests: [guestRequest('confirm')],
      guestRequestsTotal: 25,
    );

    expect(summary.guestReservations, 25);
  });

  test('no data counts as zero', () {
    final summary = ParkingSummary.fromSources(
      allocations: const [],
      slotRequests: const [],
      guestRequests: const [],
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
      guestRequests: const [],
      isDemoData: false,
    );

    expect(summary.isDemoData, isFalse);
  });
}
