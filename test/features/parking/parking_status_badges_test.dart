import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/guest_parking_display_status.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_form_widgets.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_reservation_widgets.dart';
import 'package:test/features/parking/presentation/widgets/slot_request_widgets.dart';

Future<void> pumpBadge(WidgetTester tester, Widget badge) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        home: Scaffold(body: Center(child: badge)),
      ),
    ),
  );
}

Color? textColor(WidgetTester tester, String label) {
  return tester.widget<Text>(find.text(label)).style?.color;
}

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
  testWidgets('Guest Parking request statuses render white text', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    final past = now.subtract(const Duration(hours: 2));
    final statuses = <GuestParkingDisplayStatus>[
      GuestParkingDisplayStatus.fromRawState('allotted'),
      GuestParkingDisplayStatus.fromRawState('expired'),
      GuestParkingDisplayStatus.fromRawState('cancelled'),
      GuestParkingDisplayStatus.fromRawState('rejected'),
      GuestParkingDisplayStatus.fromRawState('invoiced'),
      GuestParkingDisplayStatus.fromRawState('mystery'),
      GuestParkingDisplayStatus.resolve(
        request(visitTo: past, checkIn: past),
        now: now,
      ),
    ];

    for (final status in statuses) {
      await pumpBadge(tester, GuestParkingRequestStatusPill(status: status));
      expect(
        textColor(tester, status.label),
        Colors.white,
        reason: 'Guest Parking status "${status.label}" should be white',
      );
    }
  });

  testWidgets('slot request statuses render white text', (tester) async {
    for (final status in ParkingSlotRequestStatus.values) {
      await pumpBadge(tester, SlotRequestStatusPill(status: status));
      expect(
        textColor(tester, status.label),
        Colors.white,
        reason: 'slot request status "${status.label}" should be white',
      );
    }
  });

  testWidgets('availability status badge renders white text', (tester) async {
    const entry = ParkingAvailabilityEntry(
      space: ParkingSpace(
        id: '1',
        slot: 'B1-01',
        level: 'B1',
        type: ParkingSpaceType.guest,
        status: ParkingStatus.available,
        monthlyFee: 0,
        vehicle: '',
        licensePlate: '',
        assignedTo: '',
        isGuestBookable: true,
      ),
      isAvailable: true,
    );

    await pumpBadge(
      tester,
      GuestSpotCard(entry: entry, selected: false, onTap: null),
    );

    expect(textColor(tester, 'Available'), Colors.white);
  });
}
