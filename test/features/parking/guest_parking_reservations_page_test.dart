import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_reservations_page.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_reservation_widgets.dart';

import 'support/parking_test_support.dart';

GuestParkingReservation reservation({
  required String id,
  required String visitorName,
  GuestParkingReservationStatus status = GuestParkingReservationStatus.reserved,
  DateTime? createdAt,
}) {
  return GuestParkingReservation(
    id: id,
    visitorName: visitorName,
    phone: '555',
    vehicleMake: 'Toyota',
    licensePlate: 'KLM-2210',
    spotId: 'space-b2-126',
    spotLabel: 'B2-126',
    arrivalAt: DateTime.utc(2026, 9, 25, 14),
    expectedDepartureAt: DateTime.utc(2026, 9, 25, 20),
    status: status,
    createdAt: createdAt ?? DateTime.utc(2026, 9, 24),
  );
}

Future<void> pumpGuestReservationsPage(
  WidgetTester tester, {
  List<GuestParkingReservation>? reservations,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  Get.put<ParkingController>(
    ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(
          ParkingLocalDataSource(
            guestParkingReservations: reservations ?? const [],
            slotRequests: const [],
          ),
          FakeParkingRemoteDataSource(),
        ),
      ),
    ),
  );

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) =>
          GetMaterialApp(home: const GuestParkingReservationsPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the full-list route is not the registration form route', () {
    expect(
      AppRoutes.parkingGuestReservations,
      isNot(AppRoutes.guestParkingForm),
    );
  });

  testWidgets('lists every reservation', (tester) async {
    await pumpGuestReservationsPage(
      tester,
      reservations: [
        reservation(id: 'g1', visitorName: 'First Guest'),
        reservation(id: 'g2', visitorName: 'Second Guest'),
        reservation(id: 'g3', visitorName: 'Third Guest'),
        reservation(id: 'g4', visitorName: 'Fourth Guest'),
      ],
    );

    expect(find.byType(GuestParkingReservationCard), findsNWidgets(4));
    expect(find.text('First Guest'), findsOneWidget);
    expect(find.text('Fourth Guest'), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no reservations', (
    tester,
  ) async {
    await pumpGuestReservationsPage(tester);

    expect(find.text('No guest parking reservations'), findsOneWidget);
  });

  testWidgets('cancelling a reserved reservation updates its status', (
    tester,
  ) async {
    await pumpGuestReservationsPage(
      tester,
      reservations: [reservation(id: 'g1', visitorName: 'First Guest')],
    );

    expect(find.text('Reserved'), findsOneWidget);

    await tester.tap(find.text('Cancel reservation'));
    await tester.pumpAndSettle();

    // Confirm inside the dialog (the card button has the same label).
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel reservation'));
    await tester.pumpAndSettle();

    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Cancel reservation'), findsNothing);
  });

  testWidgets('no Admin check-in or check-out actions are exposed', (
    tester,
  ) async {
    await pumpGuestReservationsPage(
      tester,
      reservations: [
        reservation(
          id: 'g1',
          visitorName: 'First Guest',
          status: GuestParkingReservationStatus.checkedIn,
        ),
      ],
    );

    expect(find.text('Check in'), findsNothing);
    expect(find.text('Check out'), findsNothing);
  });
}
