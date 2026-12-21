import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/widgets/app_buttons.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/parking_page.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_reservation_widgets.dart';
import 'package:test/features/parking/presentation/widgets/slot_request_widgets.dart';

import 'support/parking_test_support.dart';

/// Counts the parking loads triggered by the page so a test can prove the
/// Request parking action never refreshes.
class _RecordingParkingRepository extends ParkingRepositoryImpl {
  _RecordingParkingRepository(super.localDataSource, super.remoteDataSource);

  int guestLoads = 0;
  int slotLoads = 0;

  @override
  Future<List<GuestParkingReservation>> getGuestParkingReservations() {
    guestLoads++;
    return super.getGuestParkingReservations();
  }

  @override
  Future<List<ParkingSlotRequest>> getSlotRequests() {
    slotLoads++;
    return super.getSlotRequests();
  }
}

ParkingSlotRequest _buildSlotRequest(int index) {
  return ParkingSlotRequest(
    id: 'PSR-00$index',
    requestedSlots: 1,
    requestDate: DateTime(2026, 9, index),
    preferredStartDate: DateTime(2026, 10, 1),
    reason: 'Need an extra bay',
    status: ParkingSlotRequestStatus.pending,
    parkingType: ParkingType.assigned,
  );
}

GuestParkingRequestSummary _buildGuestRequest(int index) {
  return GuestParkingRequestSummary(
    id: index,
    name: 'Guest Parking',
    stateValue: 'confirm',
    visitorName: 'Guest $index',
    plateNumber: 'KLM-221$index',
    tower: 'Tower A',
    slot: 'P-0$index',
    visitFrom: DateTime.utc(2026, 12, 16, 9),
    visitTo: DateTime.utc(2026, 12, 16, 13),
    canCancel: false,
  );
}

typedef ParkingHarness = ({
  _RecordingParkingRepository repository,
  FakeParkingRemoteDataSource remote,
  ParkingController controller,
});

Future<ParkingHarness> _pumpParkingPage(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  List<ParkingSlotRequest>? slotRequests,
  List<GuestParkingRequestSummary>? guestRequests,
  ThemeData? theme,
  Size size = const Size(390, 844),
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remoteDataSource = remote ?? FakeParkingRemoteDataSource();
  if (guestRequests != null) {
    remoteDataSource.listResponse = GuestParkingRequestsResponse(
      items: guestRequests,
      page: 1,
      limit: 20,
      total: guestRequests.length,
    );
  }
  final repository = _RecordingParkingRepository(
    ParkingLocalDataSource(
      slotRequests: slotRequests ?? const [],
      guestParkingReservations: const [],
    ),
    remoteDataSource,
  );
  final controller = ParkingController(ParkingUseCases(repository));
  Get.put<ParkingController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 2400),
      builder: (context, _) => GetMaterialApp(
        theme: theme,
        initialRoute: AppRoutes.parking,
        getPages: [
          GetPage(name: AppRoutes.parking, page: () => const ParkingPage()),
          GetPage(
            name: AppRoutes.guestParkingForm,
            page: () => const Scaffold(body: Text('guest-form-marker')),
          ),
          GetPage(
            name: AppRoutes.parkingSlotRequests,
            page: () => const Scaffold(body: Text('slot-requests-marker')),
          ),
          GetPage(
            name: AppRoutes.parkingGuestReservations,
            page: () => const Scaffold(body: Text('guest-reservations-marker')),
          ),
        ],
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (
    repository: repository,
    remote: remoteDataSource,
    controller: controller,
  );
}

void main() {
  testWidgets('shows only the API allocations with their statuses', (
    tester,
  ) async {
    await _pumpParkingPage(tester);

    // Summary is backed by the allocations response.
    expect(find.byKey(const Key('parking-summary-card')), findsOneWidget);
    expect(find.text('Parking overview'), findsOneWidget);
    expect(find.text('2 assigned'), findsOneWidget);

    expect(find.text('My parking spaces'), findsOneWidget);
    expect(find.text('B1-A-012'), findsOneWidget);
    expect(find.text('B1-A-020'), findsOneWidget);
    expect(find.text('Resident Zone A'), findsNWidgets(2));
    expect(find.text('Permanent'), findsOneWidget);
    expect(find.text('Rented'), findsOneWidget);

    // No building demo spaces, level text, occupancy or vehicle details.
    expect(find.text('B2-126'), findsNothing);
    expect(find.text('B1-041'), findsNothing);
    expect(find.text('B1-042'), findsNothing);
    expect(find.text('Occupied'), findsNothing);
    expect(find.text('Available'), findsNothing);
    expect(find.textContaining('Basement'), findsNothing);
    expect(find.text('Edit'), findsNothing);

    // Access log is gone from this page.
    expect(find.text('Access log'), findsNothing);
    expect(find.text('Building spaces'), findsNothing);

    // The Visitor feature is not exposed from Parking.
    expect(find.widgetWithText(AppOutlinedButton, 'Visitors'), findsNothing);
    expect(find.byIcon(Icons.people_outline_rounded), findsNothing);

    // Previews stay hidden with no requests or reservations.
    expect(find.byKey(const Key('slot-requests-section')), findsNothing);
    expect(find.byKey(const Key('guest-reservations-section')), findsNothing);
  });

  testWidgets('renders the S001 allocation fixture', (tester) async {
    final remote = FakeParkingRemoteDataSource(
      response: MyParkingResponse.parse({
        'unit_id': 1,
        'unit': 'Tower A - Unit 101',
        'tower': 'Tower A',
        'max_visit_hours': 72,
        'allocations': [
          {
            'id': 2,
            'slot': 'S001',
            'zone': {'id': 1, 'name': 'Zone1'},
            'free': false,
            'permanent': false,
          },
        ],
      }),
    );
    await _pumpParkingPage(tester, remote: remote);

    expect(find.text('S001'), findsOneWidget);
    expect(find.text('Zone1'), findsOneWidget);
    expect(find.text('Rented'), findsOneWidget);
    expect(find.text('Permanent'), findsNothing);
    expect(find.text('1 assigned'), findsOneWidget);

    // `free: false` is not physical occupancy.
    expect(find.text('Occupied'), findsNothing);
    expect(find.text('Available'), findsNothing);
  });

  testWidgets('app bar refresh reloads My Parking', (tester) async {
    final harness = await _pumpParkingPage(tester);
    expect(harness.remote.calls, 1);

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();

    expect(harness.remote.calls, 2);
  });

  testWidgets('empty allocations show the empty state and keep actions', (
    tester,
  ) async {
    await _pumpParkingPage(
      tester,
      remote: FakeParkingRemoteDataSource(response: emptyMyParking()),
    );

    expect(find.text('No parking space assigned'), findsOneWidget);
    expect(find.text('B1-A-012'), findsNothing);
    expect(
      find.widgetWithText(AppOutlinedButton, 'Guest parking'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(AppOutlinedButton, 'Request parking'),
      findsOneWidget,
    );
  });

  testWidgets('Request parking opens the slot request sheet without a reload', (
    tester,
  ) async {
    final harness = await _pumpParkingPage(tester);
    expect(harness.repository.guestLoads, 1);
    expect(harness.repository.slotLoads, 1);

    await tester.tap(find.widgetWithText(AppOutlinedButton, 'Request parking'));
    await tester.pumpAndSettle();

    expect(find.text('Request Additional Parking Slot'), findsOneWidget);
    expect(harness.repository.guestLoads, 1);
    expect(harness.repository.slotLoads, 1);

    // The app-bar refresh is still the only refresh action.
    await tester.tap(find.byKey(const Key('slot-request-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();

    expect(harness.repository.guestLoads, 2);
    expect(harness.repository.slotLoads, 2);
  });

  testWidgets('Guest parking opens the existing guest parking flow', (
    tester,
  ) async {
    await _pumpParkingPage(tester);

    await tester.tap(find.widgetWithText(AppOutlinedButton, 'Guest parking'));
    await tester.pumpAndSettle();

    expect(find.text('guest-form-marker'), findsOneWidget);
  });

  testWidgets('slot request preview caps at three and View all navigates', (
    tester,
  ) async {
    await _pumpParkingPage(
      tester,
      slotRequests: [for (var i = 1; i <= 4; i++) _buildSlotRequest(i)],
    );

    expect(find.byKey(const Key('slot-requests-section')), findsOneWidget);
    expect(find.byType(SlotRequestCard), findsNWidgets(3));

    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();

    expect(find.text('slot-requests-marker'), findsOneWidget);
  });

  testWidgets('slot request card opens the details sheet', (tester) async {
    await _pumpParkingPage(tester, slotRequests: [_buildSlotRequest(1)]);

    await tester.tap(find.byType(SlotRequestCard).first);
    await tester.pumpAndSettle();

    expect(find.text('Request Details'), findsOneWidget);
  });

  testWidgets('guest preview caps at three and View all opens the full list', (
    tester,
  ) async {
    await _pumpParkingPage(
      tester,
      guestRequests: [for (var i = 1; i <= 4; i++) _buildGuestRequest(i)],
    );

    expect(find.byKey(const Key('guest-reservations-section')), findsOneWidget);
    expect(find.byType(GuestParkingRequestCard), findsNWidgets(3));

    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();

    expect(find.text('guest-reservations-marker'), findsOneWidget);
  });

  testWidgets('page sections appear in the agreed order', (tester) async {
    await _pumpParkingPage(
      tester,
      size: const Size(390, 1600),
      slotRequests: [_buildSlotRequest(1)],
      guestRequests: [_buildGuestRequest(1)],
    );

    double top(Finder finder) => tester.getTopLeft(finder).dy;

    final summary = top(find.byKey(const Key('parking-summary-card')));
    final myParking = top(find.text('My parking spaces'));
    final actions = top(
      find.widgetWithText(AppOutlinedButton, 'Guest parking'),
    );
    final slotRequests = top(find.byKey(const Key('slot-requests-section')));
    final guestReservations = top(
      find.byKey(const Key('guest-reservations-section')),
    );

    expect(summary, lessThan(myParking));
    expect(myParking, lessThan(actions));
    expect(actions, lessThan(slotRequests));
    expect(slotRequests, lessThan(guestReservations));
  });

  testWidgets('API failure shows a section-local retry', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..error = const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      );

    await _pumpParkingPage(tester, remote: remote);

    expect(find.text('Unable to load parking spaces'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(
      find.widgetWithText(AppOutlinedButton, 'Request parking'),
      findsOneWidget,
    );

    remote.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('B1-A-012'), findsOneWidget);
  });

  testWidgets('loading keeps the actions visible', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..pending = Completer<MyParkingResponse>();

    await _pumpParkingPage(tester, remote: remote, settle: false);

    expect(find.text('Loading your parking spaces…'), findsOneWidget);
    expect(
      find.widgetWithText(AppOutlinedButton, 'Request parking'),
      findsOneWidget,
    );

    remote.pending!.complete(sampleMyParking());
    await tester.pump();
    await tester.pump();
  });

  testWidgets('renders on a narrow screen', (tester) async {
    await _pumpParkingPage(tester, size: const Size(320, 640));

    expect(tester.takeException(), isNull);
    expect(find.text('Request parking'), findsOneWidget);
  });

  testWidgets('renders in dark theme', (tester) async {
    await _pumpParkingPage(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.text('B1-A-012'), findsOneWidget);
  });
}
