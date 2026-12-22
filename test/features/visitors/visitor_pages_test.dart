import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/core/files/pdf_file_saver.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/features/visitors/data/repositories/parking_visitor_repository_impl.dart';
import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_parking_request.dart';
import 'package:test/features/visitors/domain/usecases/parking_visitor_usecases.dart';
import 'package:test/features/visitors/presentation/controllers/parking_visitor_controller.dart';
import 'package:test/features/visitors/presentation/pages/visitor_detail_page.dart';
import 'package:test/features/visitors/presentation/pages/visitor_list_page.dart';
import 'package:test/features/visitors/presentation/pages/visitors_page.dart';
import 'package:test/features/visitors/presentation/widgets/visitor_summary_card.dart';

import '../parking/support/parking_test_support.dart';

class _FakePdfFileSaver extends PdfFileSaver {
  _FakePdfFileSaver();

  final List<String> savedNames = [];

  @override
  Future<PdfSaveResult> save({
    required Uint8List bytes,
    required String fileName,
  }) async {
    savedNames.add(fileName);
    return PdfSaveResult(fileName: fileName, location: 'memory/$fileName');
  }
}

VisitorSummary visitor({
  required int id,
  String name = 'Aung Aung',
  String state = 'submitted',
  int? parkingRequestId,
  DateTime? visitFrom,
  DateTime? visitTo,
  DateTime? checkIn,
  DateTime? checkOut,
  bool hasCheckInOutEvidence = false,
}) {
  return VisitorSummary(
    id: id,
    reference: 'VIS/2026/000$id',
    name: name,
    stateValue: state,
    parkingRequestId: parkingRequestId,
    visitFrom: visitFrom,
    visitTo: visitTo,
    checkIn: checkIn,
    checkOut: checkOut,
    hasCheckInOutEvidence: hasCheckInOutEvidence,
  );
}

Future<FakeParkingRemoteDataSource> pumpVisitorsPage(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remoteDataSource = remote ?? FakeParkingRemoteDataSource();
  Get.put<ParkingVisitorController>(
    ParkingVisitorController(
      ParkingVisitorUseCases(
        ParkingVisitorRepositoryImpl(remoteDataSource),
      ),
    ),
  );

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        initialRoute: AppRoutes.parkingVisitors,
        getPages: [
          GetPage(
            name: AppRoutes.parkingVisitors,
            page: () => const VisitorListPage(),
          ),
          GetPage(
            name: AppRoutes.parkingVisitorDetail,
            page: () => const Scaffold(body: Text('visitor-detail-marker')),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return remoteDataSource;
}

Future<(FakeParkingRemoteDataSource, _FakePdfFileSaver)> pumpVisitorDetailPage(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  int visitorId = 7,
  VisitorDetail? preloaded,
  DateTime Function()? now,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remoteDataSource = remote ?? FakeParkingRemoteDataSource();
  final saver = _FakePdfFileSaver();
  final controller = ParkingVisitorController(
    ParkingVisitorUseCases(
      ParkingVisitorRepositoryImpl(remoteDataSource),
    ),
    pdfFileSaver: saver,
  );
  if (preloaded != null) controller.visitorDetails.value = preloaded;
  Get.put<ParkingVisitorController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        home: VisitorDetailPage(visitorId: visitorId, now: now),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (remoteDataSource, saver);
}

Future<FakeParkingRemoteDataSource> pumpVisitorHub(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remoteDataSource = remote ?? FakeParkingRemoteDataSource();
  Get.put<ParkingVisitorController>(
    ParkingVisitorController(
      ParkingVisitorUseCases(
        ParkingVisitorRepositoryImpl(remoteDataSource),
      ),
    ),
  );

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        initialRoute: AppRoutes.visitors,
        getPages: [
          GetPage(
            name: AppRoutes.visitors,
            page: () => const VisitorsPage(),
          ),
          GetPage(
            name: AppRoutes.visitorRegister,
            page: () => const Scaffold(body: Text('register-marker')),
          ),
          GetPage(
            name: AppRoutes.visitorDetail,
            page: () => const Scaffold(body: Text('detail-marker')),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return remoteDataSource;
}

void main() {
  test('the lobby and guest parking visitor routes are distinct', () {
    expect(AppRoutes.visitors, isNot(AppRoutes.parkingVisitors));
    expect(AppRoutes.parkingVisitors, '/parking/visitors');
    expect(AppRoutes.parkingVisitorDetail, '/parking/visitors/detail');
  });

  testWidgets('each visitor route resolves to its own destination', (
    tester,
  ) async {
    addTearDown(Get.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.visitors,
        getPages: [
          GetPage(
            name: AppRoutes.visitors,
            page: () => const Scaffold(body: Text('lobby-visitors-marker')),
          ),
          GetPage(
            name: AppRoutes.parkingVisitors,
            page: () => const Scaffold(body: Text('guest-visitors-marker')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('lobby-visitors-marker'), findsOneWidget);

    Get.toNamed(AppRoutes.parkingVisitors);
    await tester.pumpAndSettle();

    expect(find.text('guest-visitors-marker'), findsOneWidget);
    expect(find.text('lobby-visitors-marker'), findsNothing);
  });

  group('visitor list', () {
    testWidgets('the guest parking page has its own title', (tester) async {
      await pumpVisitorsPage(tester);

      expect(find.text('Guest parking visitors'), findsOneWidget);
      // The lobby Visitors page keeps its own title.
      expect(find.text('Visitors'), findsNothing);
    });

    testWidgets('renders the API visitors', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [
            visitor(id: 7, name: 'Aung Aung', parkingRequestId: 21),
            visitor(id: 8, name: 'Su Su', state: 'cancelled'),
            visitor(
              id: 9,
              name: 'Kyaw Kyaw',
              visitTo: DateTime.now().toUtc().subtract(
                const Duration(days: 1),
              ),
            ),
          ],
          page: 1,
          limit: 20,
          total: 3,
        );

      await pumpVisitorsPage(tester, remote: remote);

      expect(find.text('Aung Aung'), findsOneWidget);
      expect(find.text('Su Su'), findsOneWidget);
      // Submitted is never shown as a badge.
      expect(find.text('Submitted'), findsNothing);
      expect(find.text('Cancelled'), findsOneWidget);
      // The list has no check-in/check-out evidence, so it must not claim
      // Expired for a past submitted visit.
      expect(find.text('Expired'), findsNothing);
      expect(find.text('Parking request #21'), findsOneWidget);
    });

    testWidgets('uses check-in/out evidence from the list response', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      final departure = now.subtract(const Duration(hours: 1));
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [
            visitor(
              id: 7,
              name: 'Overdue Visitor',
              visitTo: departure,
              checkIn: now.subtract(const Duration(hours: 3)),
              hasCheckInOutEvidence: true,
            ),
            visitor(
              id: 8,
              name: 'Checked Out Visitor',
              visitTo: departure,
              checkIn: now.subtract(const Duration(hours: 3)),
              checkOut: now,
              hasCheckInOutEvidence: true,
            ),
            visitor(
              id: 9,
              name: 'Checked In Visitor',
              visitTo: now.add(const Duration(hours: 1)),
              checkIn: now.subtract(const Duration(hours: 1)),
              hasCheckInOutEvidence: true,
            ),
          ],
          page: 1,
          limit: 20,
          total: 3,
        );

      await pumpVisitorsPage(tester, remote: remote);

      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Checked out'), findsOneWidget);
      expect(find.text('Checked in'), findsOneWidget);
      expect(find.text('Submitted'), findsNothing);
    });

    testWidgets('shows the empty state', (tester) async {
      await pumpVisitorsPage(tester);

      expect(find.text('No visitors'), findsOneWidget);
    });

    testWidgets('shows an error with retry', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListError = const ApiException(
          'No connection. Check your network and try again.',
          kind: ApiFailureKind.network,
        );

      await pumpVisitorsPage(tester, remote: remote);

      expect(find.text('Unable to load visitors'), findsOneWidget);

      remote.visitorsListError = null;
      remote.visitorsListResponse = VisitorListResponse(
        items: [visitor(id: 7)],
        page: 1,
        limit: 20,
        total: 1,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Aung Aung'), findsOneWidget);
    });

    testWidgets('loads the next page on request', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [
            visitor(id: 7),
            visitor(id: 8, name: 'Su Su'),
          ],
          page: 1,
          limit: 20,
          total: 3,
        );

      await pumpVisitorsPage(tester, remote: remote);
      expect(
        find.byKey(const Key('parking-visitors-load-more')),
        findsOneWidget,
      );

      remote.visitorsListResponse = VisitorListResponse(
        items: [visitor(id: 9, name: 'Kyaw Kyaw')],
        page: 2,
        limit: 20,
        total: 3,
      );
      await tester.tap(find.byKey(const Key('parking-visitors-load-more')));
      await tester.pumpAndSettle();

      expect(find.text('Kyaw Kyaw'), findsOneWidget);
      expect(find.byKey(const Key('parking-visitors-load-more')), findsNothing);
    });

    testWidgets('a visitor opens the visitor detail route', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [visitor(id: 7)],
          page: 1,
          limit: 20,
          total: 1,
        );

      await pumpVisitorsPage(tester, remote: remote);
      await tester.tap(find.text('Aung Aung'));
      await tester.pumpAndSettle();

      expect(find.text('visitor-detail-marker'), findsOneWidget);
    });
  });

  group('visitor detail', () {
    testWidgets('renders the visitor fields', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          reference: 'VIS/2026/0007',
          phone: '09******678',
          stateValue: 'submitted',
          hostUnit: 'Tower A - 1001',
          hasVehicle: true,
          plateNumber: 'YGN-1234',
          parkingRequestId: 21,
          parkingState: 'new',
          canCancel: true,
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Aung Aung'), findsOneWidget);
      expect(find.text('VIS/2026/0007'), findsWidgets);
      expect(find.text('09******678'), findsOneWidget);
      expect(find.text('YGN-1234'), findsOneWidget);
      expect(find.text('#21'), findsOneWidget);
    });

    testWidgets('downloads the pass using the Visitor ID', (tester) async {
      final (remote, saver) = await pumpVisitorDetailPage(tester);

      await tester.tap(find.byKey(const Key('visitor-pass-download')));
      await tester.pumpAndSettle();

      // Visitor ID 7 - never the parking request id.
      expect(remote.passVisitorIds, [7]);
      expect(saver.savedNames.single, 'Visitor-Pass-VIS-7.pdf');
    });

    testWidgets('cancels the visitor after confirmation', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          canCancel: true,
        );
      await pumpVisitorDetailPage(tester, remote: remote);

      await tester.tap(find.byKey(const Key('visitor-cancel')));
      await tester.pumpAndSettle();

      expect(find.text('Cancel this visitor?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel visitor'));
      await tester.pumpAndSettle();

      expect(remote.cancelledVisitorIds, [7]);
    });

    testWidgets('hides cancel when the backend says it is not allowed', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = const VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          canCancel: false,
        );
      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.byKey(const Key('visitor-cancel')), findsNothing);
    });

    testWidgets('shows the assigned slot read-only without slot actions', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = const VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          canCancel: false,
          parkingRequest: VisitorParkingRequest(
            id: 21,
            stateValue: 'allotted',
            slot: 'P-01',
            tower: 'Tower A',
          ),
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('P-01'), findsOneWidget);
      expect(find.text('Allocated'), findsOneWidget);
      expect(find.text('Select slot'), findsNothing);
      expect(find.text('Change slot'), findsNothing);
      expect(find.text('Confirm slot'), findsNothing);
      expect(find.byKey(const Key('visitor-cancel')), findsNothing);
    });

    testWidgets('hides the submitted badge before departure', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: DateTime.now().toUtc().add(const Duration(days: 1)),
          canCancel: true,
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Submitted'), findsNothing);
      expect(find.text('Expired'), findsNothing);
    });

    testWidgets('shows overdue after departure with check-in but no check-out', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          parkingRequest: VisitorParkingRequest(
            id: 21,
            stateValue: 'allotted',
            checkIn: DateTime.now().toUtc().subtract(const Duration(days: 2)),
          ),
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Expired'), findsNothing);
    });

    testWidgets('shows expired after departure with no check-in', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          parkingRequest: const VisitorParkingRequest(
            id: 21,
            stateValue: 'new',
          ),
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Expired'), findsOneWidget);
      expect(find.text('Overdue'), findsNothing);
    });

    testWidgets('shows checked in before departure', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: DateTime.now().toUtc().add(const Duration(days: 1)),
          parkingRequest: VisitorParkingRequest(
            id: 21,
            stateValue: 'allotted',
            checkIn: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
          ),
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Checked in'), findsOneWidget);
    });

    testWidgets('detail uses summary check fields without a nested request', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: now.subtract(const Duration(hours: 1)),
          checkIn: now.subtract(const Duration(hours: 3)),
          hasCheckInOutEvidence: true,
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Overdue'), findsOneWidget);
    });

    testWidgets('does not expire a checked-out visit', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          parkingRequest: VisitorParkingRequest(
            id: 21,
            stateValue: 'allotted',
            checkIn: DateTime.now().toUtc().subtract(const Duration(days: 2)),
            checkOut: DateTime.now().toUtc().subtract(const Duration(days: 1)),
          ),
        );

      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Checked out'), findsOneWidget);
      expect(find.text('Expired'), findsNothing);
      expect(find.text('Overdue'), findsNothing);
      expect(find.text('Submitted'), findsNothing);
    });

    testWidgets('reopening the same id forces a fresh detail fetch', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource();

      await pumpVisitorDetailPage(
        tester,
        remote: remote,
        preloaded: const VisitorDetail(
          id: 7,
          name: 'Old cached name',
          stateValue: 'submitted',
        ),
      );

      expect(remote.visitorDetailCalls, 1);
      expect(find.text('Ko Aung'), findsOneWidget);
    });

    testWidgets('the visit_to boundary updates the status', (tester) async {
      var current = DateTime.utc(2026, 12, 22, 3, 30);
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: current.add(const Duration(seconds: 1)),
          parkingRequest: const VisitorParkingRequest(
            id: 21,
            stateValue: 'new',
          ),
        );

      await pumpVisitorDetailPage(
        tester,
        remote: remote,
        now: () => current,
      );
      expect(find.text('Expired'), findsNothing);

      current = current.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('Expired'), findsOneWidget);
    });

    testWidgets('app resume forces a detail refresh', (tester) async {
      final remote = FakeParkingRemoteDataSource();
      await pumpVisitorDetailPage(tester, remote: remote);
      expect(remote.visitorDetailCalls, 1);

      remote.visitorDetailResponse = const VisitorDetail(
        id: 7,
        name: 'Updated from admin',
        stateValue: 'submitted',
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(remote.visitorDetailCalls, 2);
      expect(find.text('Updated from admin'), findsOneWidget);
    });

    testWidgets('the boundary timer is safe after disposal', (tester) async {
      var current = DateTime.utc(2026, 12, 22, 3, 30);
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'submitted',
          visitTo: current.add(const Duration(seconds: 1)),
          parkingRequest: const VisitorParkingRequest(
            id: 21,
            stateValue: 'new',
          ),
        );
      await pumpVisitorDetailPage(
        tester,
        remote: remote,
        now: () => current,
      );

      await tester.pumpWidget(const SizedBox());
      current = current.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      expect(tester.takeException(), isNull);
    });

    testWidgets('hides cancel for an already cancelled visitor', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailResponse = const VisitorDetail(
          id: 7,
          name: 'Aung Aung',
          stateValue: 'cancelled',
          canCancel: true,
        );
      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.byKey(const Key('visitor-cancel')), findsNothing);
    });

    testWidgets('shows an error with retry', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorDetailError = const ApiException(
          'Visitor not found.',
          kind: ApiFailureKind.notFound,
          statusCode: 404,
        );
      await pumpVisitorDetailPage(tester, remote: remote);

      expect(find.text('Unable to load this visitor'), findsOneWidget);

      remote.visitorDetailError = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      // The fake's default visitor is Ko Aung.
      expect(find.text('Ko Aung'), findsOneWidget);
    });
  });

  group('visitors hub', () {
    testWidgets('renders the summary, records and register action', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [
            visitor(
              id: 7,
              name: 'Aung Aung',
              visitFrom: DateTime.now().toUtc().add(const Duration(days: 1)),
            ),
            visitor(
              id: 8,
              name: 'Su Su',
              state: 'cancelled',
              visitFrom: DateTime.now().toUtc().add(const Duration(days: 1)),
            ),
          ],
          page: 1,
          limit: 20,
          total: 2,
        );

      await pumpVisitorHub(tester, remote: remote);

      expect(find.text('Visitor access'), findsOneWidget);
      expect(find.text('Registered visitors for your unit'), findsOneWidget);
      final summary = find.byType(VisitorSummaryCard);
      expect(find.text('Total visitors'), findsOneWidget);
      expect(find.text('Upcoming visits'), findsOneWidget);
      expect(
        find.descendant(of: summary, matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: summary, matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.text('Aung Aung'), findsOneWidget);
      expect(find.text('Su Su'), findsOneWidget);
      expect(find.byKey(const Key('register-visitor')), findsOneWidget);
      expect(find.byKey(const Key('visitors-load-more')), findsNothing);
    });

    testWidgets('opens the register route', (tester) async {
      await pumpVisitorHub(tester);

      await tester.tap(find.byKey(const Key('register-visitor')));
      await tester.pumpAndSettle();

      expect(find.text('register-marker'), findsOneWidget);
    });

    testWidgets('opens the visitor detail route', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [visitor(id: 7)],
          page: 1,
          limit: 20,
          total: 1,
        );
      await pumpVisitorHub(tester, remote: remote);

      await tester.tap(find.text('Aung Aung'));
      await tester.pumpAndSettle();

      expect(find.text('detail-marker'), findsOneWidget);
    });

    testWidgets('shows the empty state', (tester) async {
      await pumpVisitorHub(tester);

      expect(find.text('No visitors yet'), findsOneWidget);
    });

    testWidgets('shows an error with retry', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListError = const ApiException(
          'No connection. Check your network and try again.',
          kind: ApiFailureKind.network,
        );

      await pumpVisitorHub(tester, remote: remote);

      expect(find.text('Unable to load visitors'), findsOneWidget);

      remote.visitorsListError = null;
      remote.visitorsListResponse = VisitorListResponse(
        items: [visitor(id: 7)],
        page: 1,
        limit: 20,
        total: 1,
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Aung Aung'), findsOneWidget);
    });

    testWidgets('loads the next page on request', (tester) async {
      final remote = FakeParkingRemoteDataSource()
        ..visitorsListResponse = VisitorListResponse(
          items: [visitor(id: 7), visitor(id: 8, name: 'Su Su')],
          page: 1,
          limit: 20,
          total: 3,
        );
      await pumpVisitorHub(tester, remote: remote);

      expect(find.byKey(const Key('visitors-load-more')), findsOneWidget);

      remote.visitorsListResponse = VisitorListResponse(
        items: [visitor(id: 9, name: 'Kyaw Kyaw')],
        page: 2,
        limit: 20,
        total: 3,
      );
      await tester.tap(find.byKey(const Key('visitors-load-more')));
      await tester.pumpAndSettle();

      expect(find.text('Kyaw Kyaw'), findsOneWidget);
      expect(find.byKey(const Key('visitors-load-more')), findsNothing);
    });
  });
}
