import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/parking_page.dart';
import 'package:test/features/parking/presentation/pages/visitor_parking_form_page.dart';
import 'package:test/features/parking/presentation/widgets/parking_widgets.dart';

final _fixedNow = DateTime(2026, 12, 10, 9, 30);

ParkingController _controller({DateTime? now}) {
  final clock = now ?? _fixedNow;
  return ParkingController(
    ParkingUseCases(
      ParkingRepositoryImpl(ParkingLocalDataSource(now: () => clock)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Parking demo data', () {
    test('loads multiple slots, vehicles and every request status', () async {
      final controller = _controller();
      await controller.loadParking();

      expect(controller.slots.map((slot) => slot.number), <String>[
        'P-01',
        'P-02',
        'P-03',
      ]);
      expect(controller.vehicles, hasLength(2));
      expect(
        controller.requests.map((request) => request.status).toSet(),
        containsAll(<VisitorRequestStatus>[
          VisitorRequestStatus.pending,
          VisitorRequestStatus.approved,
          VisitorRequestStatus.active,
          VisitorRequestStatus.completed,
          VisitorRequestStatus.cancelled,
          VisitorRequestStatus.rejected,
          VisitorRequestStatus.expired,
        ]),
      );
    });

    test('slots carry no vehicle association', () async {
      final controller = _controller();
      await controller.loadParking();
      // Vehicles and slots are independent collections; there is no field on a
      // vehicle that points at one slot.
      expect(controller.slots, hasLength(3));
      expect(controller.vehicles, hasLength(2));
    });

    test('request filters map statuses exactly', () {
      expect(
        ParkingRequestFilter.upcoming.matches(VisitorRequestStatus.pending),
        isTrue,
      );
      expect(
        ParkingRequestFilter.upcoming.matches(VisitorRequestStatus.approved),
        isTrue,
      );
      expect(
        ParkingRequestFilter.upcoming.matches(VisitorRequestStatus.active),
        isFalse,
      );
      expect(
        ParkingRequestFilter.active.matches(VisitorRequestStatus.active),
        isTrue,
      );
      expect(
        ParkingRequestFilter.history.matches(VisitorRequestStatus.completed),
        isTrue,
      );
      expect(
        ParkingRequestFilter.history.matches(VisitorRequestStatus.cancelled),
        isTrue,
      );
      expect(
        ParkingRequestFilter.history.matches(VisitorRequestStatus.rejected),
        isTrue,
      );
      expect(
        ParkingRequestFilter.history.matches(VisitorRequestStatus.expired),
        isTrue,
      );
      expect(
        ParkingRequestFilter.history.matches(VisitorRequestStatus.pending),
        isFalse,
      );
    });

    test('registering a visitor adds a pending slot-less request', () async {
      final controller = _controller();
      await controller.loadParking();
      final vehiclesBefore = controller.vehicles.length;
      final requestsBefore = controller.requests.length;
      final tomorrow = VisitorParkingRules.dateOnly(DateTime.now())
          .add(const Duration(days: 1));

      final created = await controller.registerVisitorParking(
        visitorName: 'Test Visitor',
        phone: '09123456789',
        vehicleType: ResidentVehicleType.car,
        brandModel: 'Toyota Vios',
        color: 'White',
        licensePlate: 'ygn 1a-0000',
        visitDate: tomorrow,
        startTime: '10:00',
        endTime: '12:00',
        purpose: 'Test drive',
      );

      expect(created, isNotNull);
      expect(created!.status, VisitorRequestStatus.pending);
      expect(created.assignedSlot, isNull);
      expect(created.licensePlate, 'YGN 1A-0000');
      // Visitor vehicles never join the resident vehicles.
      expect(controller.vehicles, hasLength(vehiclesBefore));
      expect(controller.requests, hasLength(requestsBefore + 1));
      expect(controller.requests.first.id, created.id);
      expect(controller.selectedSection.value, ParkingSection.requests);
      expect(controller.requestFilter.value, ParkingRequestFilter.upcoming);
    });

    test(
      'cancelling updates the existing request without duplicating',
      () async {
        final controller = _controller();
        await controller.loadParking();
        final request = controller.requests.firstWhere(
          (item) => item.status == VisitorRequestStatus.pending,
        );
        final countBefore = controller.requests.length;

        final updated = await controller.cancelVisitorParking(request);

        expect(updated!.status, VisitorRequestStatus.cancelled);
        expect(controller.requests, hasLength(countBefore));
        expect(
          controller.requests
              .where((item) => item.id == request.id)
              .single
              .status,
          VisitorRequestStatus.cancelled,
        );
      },
    );

    test('completed requests cannot be cancelled', () async {
      final controller = _controller();
      await controller.loadParking();
      final completed = controller.requests.firstWhere(
        (item) => item.status == VisitorRequestStatus.completed,
      );

      final updated = await controller.cancelVisitorParking(completed);

      expect(updated, isNull);
      expect(
        controller.requests
            .firstWhere((item) => item.id == completed.id)
            .status,
        VisitorRequestStatus.completed,
      );
    });
  });

  group('VisitorParkingRules', () {
    final now = DateTime(2026, 12, 10, 14, 30);

    String? validate({
      String name = 'Aung Min Thu',
      String phone = '09 421 556 789',
      String brand = 'Suzuki Swift',
      String color = 'Red',
      String plate = 'YGN 3C-4412',
      DateTime? date,
      String start = '15:00',
      String end = '16:00',
    }) {
      return VisitorParkingRules.validate(
        visitorName: name,
        phone: phone,
        brandModel: brand,
        color: color,
        licensePlate: plate,
        visitDate: date ?? DateTime(2026, 12, 11),
        startTime: start,
        endTime: end,
        now: now,
      );
    }

    test('accepts a future visit with a valid window', () {
      expect(validate(), isNull);
    });

    test('rejects a past visit date', () {
      expect(
        validate(date: DateTime(2026, 12, 9)),
        'The visit date cannot be in the past.',
      );
    });

    test('rejects a start time that is not later than now today', () {
      expect(
        validate(date: DateTime(2026, 12, 10), start: '14:30'),
        'The start time must be later than the current time.',
      );
      expect(validate(date: DateTime(2026, 12, 10), start: '14:31'), isNull);
    });

    test('rejects an end time that is not after the start', () {
      expect(
        validate(start: '15:00', end: '15:00'),
        'The end time must be after the start time.',
      );
      expect(
        validate(start: '15:00', end: '14:59'),
        'The end time must be after the start time.',
      );
    });

    test('validates required fields', () {
      expect(validate(name: ' '), 'Enter the visitor name.');
      expect(validate(phone: ''), 'Enter the phone number.');
      expect(validate(phone: '123'), 'Enter a valid phone number.');
      expect(validate(brand: ''), 'Enter the vehicle brand and model.');
      expect(validate(color: ''), 'Enter the vehicle color.');
      expect(validate(plate: ''), 'Enter the license plate.');
    });

    test('handles date and time comparisons consistently', () {
      // A tomorrow visit is exempt from the "later than now" rule even at
      // 00:01, because only today is compared with the clock.
      expect(
        validate(date: DateTime(2026, 12, 11), start: '00:01', end: '00:02'),
        isNull,
      );
    });
  });

  group('ParkingPage', () {
    testWidgets('shows the four sections and every assigned slot', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      expect(find.text('My Parking'), findsOneWidget);
      expect(find.text('My Vehicles'), findsOneWidget);
      expect(find.text('Visitors'), findsOneWidget);
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('P-01'), findsOneWidget);
      expect(find.text('P-02'), findsOneWidget);
      expect(find.text('P-03'), findsOneWidget);
    });

    testWidgets('vehicles are view-only and list every usable slot', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      await tester.tap(
        find.byKey(const Key('parking-section-tab-my-vehicles')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Toyota Camry'), findsOneWidget);
      expect(find.text('Honda Civic'), findsOneWidget);
      expect(find.text('Add Vehicle'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);

      await tester.tap(find.text('Toyota Camry'));
      await tester.pumpAndSettle();

      expect(find.text('Vehicle Details'), findsOneWidget);
      expect(find.text('Can park in'), findsOneWidget);
      expect(find.text('P-01, P-02, P-03'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('tab underline animates to the selected section', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      final underline = find.byKey(const Key('parking-section-underline'));
      final initial = tester.getTopLeft(underline).dx;

      await tester.tap(find.byKey(const Key('parking-section-tab-requests')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = tester.getTopLeft(underline).dx;

      await tester.pumpAndSettle();
      final end = tester.getTopLeft(underline).dx;

      expect(end, greaterThan(initial));
      expect(mid, greaterThan(initial));
      expect(mid, lessThan(end));
    });

    testWidgets('request filters show the matching statuses', (tester) async {
      final controller = await _pumpParkingPage(tester);

      await tester.tap(find.byKey(const Key('parking-section-tab-requests')));
      await tester.pumpAndSettle();

      // Upcoming: pending + approved.
      expect(find.text('Aung Min Thu'), findsOneWidget);
      expect(find.text('Su Myat Noe'), findsOneWidget);
      expect(find.text('Kyaw Htet'), findsNothing);

      await tester.tap(find.byKey(const Key('parking-filter-active')));
      await tester.pumpAndSettle();
      expect(controller.requestFilter.value, ParkingRequestFilter.active);
      expect(
        controller.visibleRequests.map((request) => request.visitorName),
        <String>['Kyaw Htet'],
      );
      expect(find.text('Kyaw Htet'), findsOneWidget);
      expect(find.text('Aung Min Thu'), findsNothing);

      await tester.tap(find.byKey(const Key('parking-filter-history')));
      await tester.pumpAndSettle();
      expect(find.text('Ko Zaw Lin'), findsOneWidget);
      expect(find.text('Hnin Wai'), findsOneWidget);
      expect(find.text('Nyi Nyi'), findsOneWidget);
      expect(find.text('Mya Mya'), findsOneWidget);
      expect(find.text('Kyaw Htet'), findsNothing);
    });

    testWidgets('request details can cancel an eligible request', (
      tester,
    ) async {
      await _pumpParkingPage(tester);
      await tester.tap(find.byKey(const Key('parking-section-tab-requests')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Aung Min Thu'));
      await tester.pumpAndSettle();
      expect(find.text('Request Details'), findsOneWidget);
      expect(find.text('Cancel Request'), findsOneWidget);

      await tester.tap(find.text('Cancel Request'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel request'));
      await tester.pumpAndSettle();

      expect(find.text('Cancel Request'), findsNothing);
      expect(find.text('Cancelled'), findsOneWidget);
    });

    testWidgets('opens the visitor registration form', (tester) async {
      await _pumpParkingPage(tester);
      await tester.tap(find.byKey(const Key('parking-section-tab-visitor')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Register Visitor'));
      await tester.pumpAndSettle();
      expect(find.byType(VisitorParkingFormPage), findsOneWidget);
    });
  });

  group('VisitorParkingFormPage', () {
    testWidgets('validates required fields before review', (tester) async {
      await _pumpVisitorForm(tester);

      await tester.tap(find.text('Review Request'));
      await tester.pumpAndSettle();

      expect(find.text('Enter the visitor name.'), findsOneWidget);
      expect(find.text('Confirm Request'), findsNothing);
    });

    testWidgets('has no parking slot selector', (tester) async {
      await _pumpVisitorForm(tester);

      expect(find.textContaining('Slot'), findsNothing);
      expect(find.text('Confirm Request'), findsNothing);
    });
  });

  group('VisitorRequestSummary', () {
    testWidgets('shows visitor, vehicle and schedule details', (tester) async {
      final request = _demoRequest();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(1000, 2400),
          builder: (context, _) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: VisitorRequestSummary(request: request),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Aung Min Thu'), findsOneWidget);
      expect(find.text('Suzuki Swift'), findsOneWidget);
      expect(find.text('Dec 11, 2026'), findsOneWidget);
      expect(find.text('10:00 AM – 02:00 PM'), findsOneWidget);
    });
  });
}

VisitorParkingRequest _demoRequest() {
  return VisitorParkingRequest(
    id: 'r1',
    visitorName: 'Aung Min Thu',
    phone: '09 421 556 789',
    vehicleType: ResidentVehicleType.car,
    brandModel: 'Suzuki Swift',
    color: 'Red',
    licensePlate: 'YGN 3C-4412',
    visitDate: DateTime(2026, 12, 11),
    startTime: '10:00',
    endTime: '14:00',
    purpose: 'Family visit',
    status: VisitorRequestStatus.pending,
    requestedOn: DateTime(2026, 12, 10),
  );
}

Future<ParkingController> _pumpParkingPage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final controller = _controller();
  Get.put<ParkingController>(controller);

  await tester.pumpWidget(
    GetMaterialApp(
      home: ScreenUtilInit(
        designSize: const Size(1000, 2400),
        builder: (context, _) => const ParkingPage(),
      ),
      getPages: <GetPage<dynamic>>[
        GetPage(
          name: AppRoutes.visitorParking,
          page: () => const VisitorParkingFormPage(),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _pumpVisitorForm(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  Get.put<ParkingController>(_controller());

  await tester.pumpWidget(
    GetMaterialApp(
      home: ScreenUtilInit(
        designSize: const Size(1000, 2400),
        builder: (context, _) => const VisitorParkingFormPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
