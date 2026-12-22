import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_reservations_page.dart';
import 'package:test/features/parking/presentation/widgets/guest_parking_reservation_widgets.dart';

import 'support/parking_test_support.dart';

GuestParkingRequestSummary request({
  required int id,
  String state = 'confirm',
  String visitorName = 'Aung Aung',
  bool canCancel = false,
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) {
  return GuestParkingRequestSummary.fromJson({
    ...guestRequestJson(
      id: id,
      state: state,
      visitorName: visitorName,
      canCancel: canCancel,
    ),
    ...overrides,
  });
}

GuestParkingRequestsResponse listResponse(
  List<GuestParkingRequestSummary> items, {
  int page = 1,
  int total = 0,
}) {
  return GuestParkingRequestsResponse(
    items: items,
    page: page,
    limit: 20,
    total: total == 0 ? items.length : total,
  );
}

Future<FakeParkingRemoteDataSource> pumpGuestReservationsPage(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  ThemeData? theme,
  Size size = const Size(390, 844),
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remoteDataSource = remote ?? FakeParkingRemoteDataSource();
  Get.put<ParkingController>(
    ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(
          ParkingLocalDataSource(
            guestParkingReservations: const [],
            slotRequests: const [],
          ),
          remoteDataSource,
        ),
      ),
    ),
  );

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 2400),
      builder: (context, _) => GetMaterialApp(
        theme: theme,
        initialRoute: AppRoutes.parkingGuestReservations,
        getPages: [
          GetPage(
            name: AppRoutes.parkingGuestReservations,
            page: () => const GuestParkingReservationsPage(),
          ),
          GetPage(
            name: AppRoutes.parkingGuestReservationDetail,
            page: () => const Scaffold(body: Text('details-marker')),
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
  return remoteDataSource;
}

void main() {
  testWidgets('lists requests from the API', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([
        request(id: 21, visitorName: 'Aung Aung'),
        request(id: 22, visitorName: 'Su Su'),
      ]);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Aung Aung'), findsOneWidget);
    expect(find.text('Su Su'), findsOneWidget);
    expect(find.byType(GuestParkingRequestCard), findsNWidgets(2));
    expect(find.textContaining('YGN-1234'), findsNWidgets(2));
  });

  testWidgets('renders the documented backend statuses', (tester) async {
    final now = DateTime.now().toUtc();
    final inWindow = {
      'visit_from': now.subtract(const Duration(hours: 1)).toIso8601String(),
      'visit_to': now.add(const Duration(hours: 1)).toIso8601String(),
    };
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([
        request(id: 1, state: 'allotted', overrides: inWindow),
        request(id: 2, state: 'invoiced'),
        request(id: 3, state: 'rejected'),
        request(id: 4, state: 'cancel'),
      ]);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Allocated'), findsOneWidget);
    expect(find.text('Invoiced'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
  });

  testWidgets('unknown states render as Unknown', (tester) async {
    final now = DateTime.now().toUtc();
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([
        request(
          id: 1,
          state: 'mystery',
          overrides: {
            'visit_from': now
                .subtract(const Duration(hours: 1))
                .toIso8601String(),
            'visit_to': now.add(const Duration(hours: 1)).toIso8601String(),
          },
        ),
      ]);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Unknown'), findsOneWidget);
    expect(find.text('Confirmed'), findsNothing);
  });

  testWidgets('expired backend state renders Expired', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([request(id: 1, state: 'expired')]);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Expired'), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse(const []);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('No guest parking reservations'), findsOneWidget);
  });

  testWidgets('shows a loading state', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listPending = Completer<GuestParkingRequestsResponse>();

    await pumpGuestReservationsPage(tester, remote: remote, settle: false);

    expect(find.byType(CircularProgressIndicator), findsWidgets);

    remote.listPending!.complete(listResponse([request(id: 1)]));
    await tester.pump();
    await tester.pump();
  });

  testWidgets('shows an error with retry', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listError = const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      );

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Unable to load guest parking'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    remote.listError = null;
    remote.listResponse = listResponse([request(id: 21)]);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byType(GuestParkingRequestCard), findsOneWidget);
  });

  testWidgets('loads the next page on request', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([
        request(id: 1, visitorName: 'First'),
        request(id: 2, visitorName: 'Second'),
      ], total: 3);

    await pumpGuestReservationsPage(tester, remote: remote);
    expect(find.byType(GuestParkingRequestCard), findsNWidgets(2));
    expect(
      find.byKey(const Key('guest-reservations-load-more')),
      findsOneWidget,
    );

    remote.listResponse = listResponse(
      [request(id: 3, visitorName: 'Third')],
      page: 2,
      total: 3,
    );
    await tester.tap(find.byKey(const Key('guest-reservations-load-more')));
    await tester.pumpAndSettle();

    expect(find.byType(GuestParkingRequestCard), findsNWidgets(3));
    expect(find.text('Third'), findsOneWidget);
    expect(find.byKey(const Key('guest-reservations-load-more')), findsNothing);
  });

  testWidgets('can_cancel controls the cancel action', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([
        request(id: 1, canCancel: true),
        request(id: 2, canCancel: false),
      ]);

    await pumpGuestReservationsPage(tester, remote: remote);

    expect(find.text('Cancel request'), findsOneWidget);
  });

  testWidgets('a request card opens its details route', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([request(id: 21)]);

    await pumpGuestReservationsPage(tester, remote: remote);
    await tester.tap(find.byType(GuestParkingRequestCard).first);
    await tester.pumpAndSettle();

    expect(find.text('details-marker'), findsOneWidget);
  });

  testWidgets('renders in dark theme on a narrow screen', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([request(id: 21)]);
    await pumpGuestReservationsPage(
      tester,
      remote: remote,
      theme: AppTheme.dark,
      size: const Size(320, 640),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(GuestParkingRequestCard), findsOneWidget);
  });

  testWidgets('opening over a mounted Obx does not throw and reloads', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(Get.reset);

    final remote = FakeParkingRemoteDataSource()
      ..listResponse = listResponse([request(id: 21)])
      ..listPending = Completer<GuestParkingRequestsResponse>();
    Get.put<ParkingController>(
      ParkingController(
        ParkingUseCases(
          ParkingRepositoryImpl(
            ParkingLocalDataSource(
              guestParkingReservations: const [],
              slotRequests: const [],
            ),
            remote,
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, _) => GetMaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  // A mounted listener reproduces the build-phase conflict.
                  Obx(
                    () => Text(
                      'loading:'
                      '${Get.find<ParkingController>().isGuestParkingRequestsLoading.value}',
                    ),
                  ),
                  ElevatedButton(
                    key: const Key('open-guest-reservations'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GuestParkingReservationsPage(),
                      ),
                    ),
                    child: const Text('Open reservations'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open-guest-reservations')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // The request started after the frame and the page keeps its spinner.
    expect(remote.listCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    remote.listPending!.complete(remote.listResponse);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(GuestParkingRequestCard), findsOneWidget);

    Navigator.of(
      tester.element(find.byType(GuestParkingReservationsPage)),
    ).pop();
    await tester.pumpAndSettle();
    remote.listPending = null;
    await tester.tap(find.byKey(const Key('open-guest-reservations')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(remote.listCalls, 2);
  });
}
