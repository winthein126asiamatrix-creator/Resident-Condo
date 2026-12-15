import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/core/widgets/app_state_message.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/repositories/parking_repository.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/parking_page.dart';
import 'package:test/features/parking/presentation/pages/slot_requests_page.dart';
import 'package:test/features/parking/presentation/pages/visitor_parking_form_page.dart';
import 'package:test/features/parking/presentation/pages/visitor_requests_page.dart';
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

    test('loads slot requests and counts only approved extra slots', () async {
      final controller = _controller();
      await controller.loadParking();

      expect(controller.slotRequests.map((request) => request.id), <String>[
        'PSR-001',
        'PSR-002',
        'PSR-003',
      ]);
      expect(
        controller.slotRequests.map((request) => request.status),
        <ParkingSlotRequestStatus>[
          ParkingSlotRequestStatus.pending,
          ParkingSlotRequestStatus.approved,
          ParkingSlotRequestStatus.rejected,
        ],
      );
      // 3 assigned bays + 2 approved additional slots. The pending and the
      // rejected request add nothing.
      expect(controller.slots, hasLength(3));
      expect(controller.approvedExtraSlots, 2);
      expect(controller.entitledSlotCount, 5);
    });

    test('recent previews are latest-first, capped at three, and leave the '
        'full lists in order', () async {
      final controller = _controller();
      await controller.loadParking();

      final slotPreview = controller.recentSlotRequests;
      expect(slotPreview, hasLength(3));
      expect(slotPreview.map((request) => request.id), <String>[
        'PSR-001',
        'PSR-002',
        'PSR-003',
      ]);
      for (var index = 1; index < slotPreview.length; index++) {
        expect(
          slotPreview[index - 1].requestDate.isBefore(
            slotPreview[index].requestDate,
          ),
          isFalse,
        );
      }

      final guestPreview = controller.recentVisitorRequests;
      expect(guestPreview, hasLength(3));
      // 001 and 003 share a requested-on day; source order breaks the tie.
      expect(guestPreview.map((request) => request.id), <String>[
        'visitor-parking-001',
        'visitor-parking-003',
        'visitor-parking-002',
      ]);
      for (var index = 1; index < guestPreview.length; index++) {
        expect(
          guestPreview[index - 1].requestedOn.isBefore(
            guestPreview[index].requestedOn,
          ),
          isFalse,
        );
      }

      // The full lists are untouched for the detail pages.
      expect(controller.requests, hasLength(7));
      expect(controller.requests.first.id, 'visitor-parking-001');
      expect(controller.slotRequests, hasLength(3));
      expect(controller.slotRequests.first.id, 'PSR-001');
    });

    test('submitting a slot request adds it as pending without raising the '
        'entitlement', () async {
      final controller = _controller();
      await controller.loadParking();
      final entitledBefore = controller.entitledSlotCount;
      final countBefore = controller.slotRequests.length;

      final created = await controller.submitSlotRequest(
        requestedSlots: 1,
        // Far enough ahead of both the fixed demo clock and the real clock.
        preferredStartDate: _fixedNow.add(const Duration(days: 30)),
      );

      expect(created, isNotNull);
      expect(created!.id, 'PSR-004');
      expect(created.status, ParkingSlotRequestStatus.pending);
      expect(created.requestedSlots, 1);
      expect(controller.slotRequests, hasLength(countBefore + 1));
      expect(controller.slotRequests.first.id, 'PSR-004');
      expect(controller.entitledSlotCount, entitledBefore);
    });

    test('slot request rules reject invalid input', () {
      expect(
        SlotRequestRules.validate(
          requestedSlots: 1,
          preferredStartDate: DateTime(2026, 12, 1),
          now: _fixedNow,
        ),
        'The preferred start date cannot be in the past.',
      );
      expect(
        SlotRequestRules.validate(
          requestedSlots: 0,
          preferredStartDate: DateTime(2026, 12, 20),
          now: _fixedNow,
        ),
        'Request at least one additional slot.',
      );
      expect(
        SlotRequestRules.validate(
          requestedSlots: 1,
          preferredStartDate: null,
          now: _fixedNow,
        ),
        'Choose the preferred start date.',
      );
      expect(
        SlotRequestRules.validate(
          requestedSlots: 1,
          preferredStartDate: DateTime(2026, 12, 20),
          now: _fixedNow,
        ),
        isNull,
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
      expect(validate(name: ' '), 'Enter the guest name.');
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
    testWidgets('shows the overview sections and every assigned slot', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      expect(find.text('Resident Parking'), findsOneWidget);
      expect(find.text('New slot requests'), findsOneWidget);
      expect(find.text('Guest vehicle requests'), findsOneWidget);
      // Access Log is not part of the restored overview.
      expect(find.textContaining('Access log'), findsNothing);
      expect(find.text('P-01'), findsOneWidget);
      expect(find.text('P-02'), findsOneWidget);
      expect(find.text('P-03'), findsOneWidget);
    });

    testWidgets('overview shows the entitlement and recent slot requests', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      expect(find.text('Total Entitled Slots'), findsOneWidget);
      final entitled = tester.widget<Text>(
        find.byKey(const Key('parking-entitled-count')),
      );
      expect(entitled.data, '5');
      expect(find.text('New slot requests'), findsOneWidget);
      expect(find.text('PSR-001'), findsOneWidget);
      expect(find.text('PSR-002'), findsOneWidget);
      expect(find.text('PSR-003'), findsOneWidget);
      // Scope the status pills to the slot section: the guest preview uses
      // some of the same labels.
      Finder inSlotSection(String text) => find.descendant(
        of: find.byKey(const Key('slot-requests-section')),
        matching: find.text(text),
      );
      expect(inSlotSection('Pending'), findsOneWidget);
      expect(inSlotSection('Approved'), findsOneWidget);
      expect(inSlotSection('Rejected'), findsOneWidget);
    });

    testWidgets('guest preview is capped at three cards', (tester) async {
      await _pumpParkingPage(tester);

      expect(find.byType(VisitorRequestCard), findsNWidgets(3));
    });

    testWidgets('slot request details open from the request card', (
      tester,
    ) async {
      await _pumpParkingPage(tester);

      await tester.tap(find.byKey(const Key('slot-request-card-PSR-001')));
      await tester.pumpAndSettle();

      expect(find.text('Request Details'), findsOneWidget);
      // Parking type and request reason are no longer part of a request.
      expect(find.text('Reason'), findsNothing);
      expect(find.text('Parking type'), findsNothing);
      expect(find.text('A second car for the family.'), findsNothing);
      expect(
        find.text(
          'Extra slots are added to your entitlement only after management '
          'approves this request.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('submitting the new slot request sheet updates the list', (
      tester,
    ) async {
      final controller = await _pumpParkingPage(tester);

      await tester.tap(find.byKey(const Key('new-slot-request-button')));
      await tester.pumpAndSettle();

      expect(find.text('Request Additional Parking Slot'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('slot-request-slots-value')))
            .data,
        '1',
      );

      // Required fields are validated before anything is submitted.
      await tester.ensureVisible(find.byKey(const Key('slot-request-submit')));
      await tester.tap(find.byKey(const Key('slot-request-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Choose the preferred start date.'), findsOneWidget);
      expect(controller.slotRequests, hasLength(3));

      // The parking type and reason fields were removed from the form.
      expect(find.byKey(const Key('slot-request-type-field')), findsNothing);
      expect(find.byKey(const Key('slot-request-reason-field')), findsNothing);

      await tester.tap(find.byKey(const Key('slot-request-slots-plus')));
      await tester.pump();
      await tester.tap(find.text('Select date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('slot-request-submit')));
      await tester.tap(find.byKey(const Key('slot-request-submit')));
      await tester.pumpAndSettle();

      expect(controller.slotRequests, hasLength(4));
      expect(controller.slotRequests.first.id, 'PSR-004');
      expect(controller.slotRequests.first.requestedSlots, 2);
      expect(
        controller.slotRequests.first.status,
        ParkingSlotRequestStatus.pending,
      );
      // A pending request never raises the entitlement.
      expect(controller.entitledSlotCount, 5);
      expect(find.text('PSR-004'), findsOneWidget);
      expect(
        find.text(
          'Request submitted: Management will review your additional '
          'parking slot request.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('fits a 390 x 844 phone and opens the request sheet', (
      tester,
    ) async {
      await _pumpParkingPage(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.byKey(const Key('new-slot-request-button')),
      );
      await tester.tap(find.byKey(const Key('new-slot-request-button')));
      await tester.pumpAndSettle();

      expect(find.text('Request Additional Parking Slot'), findsOneWidget);
      expect(find.byKey(const Key('slot-request-submit')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('request filters show the matching statuses', (tester) async {
      final controller = await _pumpParkingPage(tester);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('guest-requests-section')),
          matching: find.text('View all'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VisitorRequestsPage), findsOneWidget);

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
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('guest-requests-section')),
          matching: find.text('View all'),
        ),
      );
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
      await tester.tap(find.text('Register Guest'));
      await tester.pumpAndSettle();
      expect(find.byType(VisitorParkingFormPage), findsOneWidget);
    });

    testWidgets('empty request sections are hidden with their headers', (
      tester,
    ) async {
      final controller = ParkingController(
        ParkingUseCases(_EmptyParkingRepository()),
      );
      await _pumpParkingPage(tester, controller: controller);

      expect(find.text('New slot requests'), findsNothing);
      expect(find.text('Guest vehicle requests'), findsNothing);
      expect(find.text('View all'), findsNothing);
      // The rest of the overview is still there, including the shared empty
      // state for the assigned slots.
      expect(find.text('Resident Parking'), findsOneWidget);
      expect(find.text('Register Guest'), findsOneWidget);
      expect(find.byType(AppStateMessage), findsOneWidget);
      expect(find.text('No assigned parking slots'), findsOneWidget);
    });

    testWidgets('full slot list uses the shared empty state', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(Get.reset);

      Get.put<ParkingController>(
        ParkingController(ParkingUseCases(_EmptyParkingRepository())),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          home: ScreenUtilInit(
            designSize: const Size(1000, 2400),
            builder: (context, _) => const SlotRequestsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppStateMessage), findsOneWidget);
      expect(find.text('No parking requests yet'), findsOneWidget);
    });

    testWidgets('View all opens both full request lists', (tester) async {
      await _pumpParkingPage(tester);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('slot-requests-section')),
          matching: find.text('View all'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SlotRequestsPage), findsOneWidget);
      expect(find.text('PSR-003'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('guest-requests-section')),
          matching: find.text('View all'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VisitorRequestsPage), findsOneWidget);
    });
  });

  group('VisitorParkingFormPage', () {
    testWidgets('validates required fields before review', (tester) async {
      await _pumpVisitorForm(tester);

      await tester.tap(find.text('Review Request'));
      await tester.pumpAndSettle();

      expect(find.text('Enter the guest name.'), findsOneWidget);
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

Future<ParkingController> _pumpParkingPage(
  WidgetTester tester, {
  Size size = const Size(1000, 2400),
  ParkingController? controller,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final resolved = controller ?? _controller();
  Get.put<ParkingController>(resolved);

  await tester.pumpWidget(
    GetMaterialApp(
      home: ScreenUtilInit(
        designSize: size,
        builder: (context, _) => const ParkingPage(),
      ),
      getPages: <GetPage<dynamic>>[
        GetPage(
          name: AppRoutes.visitorParking,
          page: () => const VisitorParkingFormPage(),
        ),
        GetPage(
          name: AppRoutes.parkingSlotRequests,
          page: () => const SlotRequestsPage(),
        ),
        GetPage(
          name: AppRoutes.parkingGuestRequests,
          page: () => const VisitorRequestsPage(),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return resolved;
}

class _EmptyParkingRepository implements ParkingRepository {
  @override
  Future<List<ParkingSlot>> getMySlots() async => const <ParkingSlot>[];

  @override
  Future<List<ResidentVehicle>> getMyVehicles() async =>
      const <ResidentVehicle>[];

  @override
  Future<List<VisitorParkingRequest>> getVisitorRequests() async =>
      const <VisitorParkingRequest>[];

  @override
  Future<List<ParkingSlotRequest>> getSlotRequests() async =>
      const <ParkingSlotRequest>[];

  @override
  Future<ParkingSlotRequest> submitSlotRequest(
    ParkingSlotRequest request,
  ) async => request;

  @override
  Future<VisitorParkingRequest> registerVisitorParking(
    VisitorParkingRequest request,
  ) async => request;

  @override
  Future<VisitorParkingRequest> cancelVisitorParking(
    VisitorParkingRequest request,
  ) async => request;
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
