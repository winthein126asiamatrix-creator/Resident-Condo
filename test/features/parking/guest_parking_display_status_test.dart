import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_display_status.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';

GuestParkingRequestSummary request({
  String state = 'allotted',
  DateTime? visitFrom,
  DateTime? visitTo,
  DateTime? checkIn,
  DateTime? checkOut,
}) {
  return GuestParkingRequestSummary.fromJson(<String, dynamic>{
    'id': 21,
    'name': 'Visitor Parking',
    'state': state,
    'visitor_name': 'Aung Aung',
    'plate_number': 'YGN-1234',
    'tower': 'Tower A',
    'slot': 'P-01',
    'visit_from': visitFrom?.toUtc().toIso8601String(),
    'visit_to': visitTo?.toUtc().toIso8601String(),
    'check_in': checkIn?.toUtc().toIso8601String(),
    'check_out': checkOut?.toUtc().toIso8601String(),
    'can_cancel': true,
  });
}

void main() {
  final now = DateTime.utc(2026, 12, 22, 3, 30); // 10:00 Asia/Yangon
  final past = now.subtract(const Duration(hours: 2));
  final future = now.add(const Duration(hours: 2));

  GuestParkingDisplayStatus resolve(
    GuestParkingRequestSummary value, {
    DateTime? at,
  }) {
    return GuestParkingDisplayStatus.resolve(value, now: at ?? now);
  }

  test('upcoming when the visit has not started', () {
    final status = resolve(request(visitFrom: future, visitTo: future));

    expect(status.kind, GuestParkingDisplayStatusKind.upcoming);
    expect(status.label, 'Upcoming');
  });

  test('checked in before expected departure', () {
    final status = resolve(
      request(visitFrom: past, visitTo: future, checkIn: past),
    );

    expect(status.kind, GuestParkingDisplayStatusKind.checkedIn);
    expect(status.label, 'Checked in');
  });

  test('overdue after expected departure without check-out', () {
    final status = resolve(
      request(visitFrom: past, visitTo: past, checkIn: past),
    );

    expect(status.kind, GuestParkingDisplayStatusKind.overdue);
    expect(status.label, 'Overdue');
    expect(status.rawState, 'allotted');
  });

  test('check-out evidence wins over overdue', () {
    final status = resolve(
      request(visitFrom: past, visitTo: past, checkIn: past, checkOut: now),
    );

    expect(status.kind, GuestParkingDisplayStatusKind.checkedOut);
    expect(status.label, 'Checked out');
  });

  test('expired when expected departure passed with no check-in', () {
    final status = resolve(request(visitFrom: past, visitTo: past));

    expect(status.kind, GuestParkingDisplayStatusKind.expired);
    expect(status.label, 'Expired');
  });

  test('backend expired state is preserved', () {
    final status = resolve(request(state: 'expired'));

    expect(status.kind, GuestParkingDisplayStatusKind.expired);
    expect(status.rawState, 'expired');
  });

  test('cancelled aliases all read Cancelled', () {
    for (final raw in ['cancel', 'cancelled', 'canceled']) {
      final status = resolve(request(state: raw));
      expect(status.kind, GuestParkingDisplayStatusKind.cancelled);
      expect(status.label, 'Cancelled');
    }
  });

  test('rejected and invoiced keep their labels', () {
    expect(resolve(request(state: 'rejected')).label, 'Rejected');
    expect(resolve(request(state: 'invoiced')).label, 'Invoiced');
  });

  test('unknown raw states stay Unknown', () {
    final status = resolve(
      request(state: 'mystery', visitFrom: past, visitTo: future),
    );

    expect(status.kind, GuestParkingDisplayStatusKind.unknown);
    expect(status.label, 'Unknown');
    expect(status.rawState, 'mystery');
  });

  test('local cancel gating hides terminal and checked-in records', () {
    expect(
      request(state: 'allotted', visitTo: future).isLocallyCancellable,
      isTrue,
    );
    for (final raw in ['expired', 'rejected', 'invoiced', 'cancel', 'cancelled']) {
      expect(request(state: raw).isLocallyCancellable, isFalse);
    }
    expect(request(checkIn: past).isLocallyCancellable, isFalse);
    expect(request(checkIn: past, checkOut: now).isLocallyCancellable, isFalse);
  });

  test('the raw-state mapping is available without timestamps', () {
    expect(
      GuestParkingDisplayStatus.fromRawState('allotted').label,
      'Allocated',
    );
    expect(
      GuestParkingDisplayStatus.fromRawState('cancelled').label,
      'Cancelled',
    );
  });
}
