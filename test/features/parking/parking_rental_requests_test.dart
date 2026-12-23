import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/core/theme/app_font_sizes.dart';
import 'package:test/core/widgets/app_font_size_scope.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/parking_page.dart';
import 'package:test/features/parking/presentation/widgets/rental_request_widgets.dart';

import 'support/parking_test_support.dart';

ParkingController _controller(FakeParkingRemoteDataSource remote) {
  return ParkingController(
    ParkingUseCases(
      ParkingRepositoryImpl(
        ParkingLocalDataSource(
          guestParkingReservations: const [],
          slotRequests: const [],
        ),
        remote,
      ),
    ),
  );
}

Future<ParkingController> _pumpParkingPage(
  WidgetTester tester,
  FakeParkingRemoteDataSource remote,
) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final controller = _controller(remote);
  Get.put<ParkingController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 2400),
      builder: (context, _) => GetMaterialApp(home: const ParkingPage()),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('ParkingSlotRequestsResponse', () {
    test('parses a submitted rental with nullable slot fields', () {
      final response = ParkingSlotRequestsResponse.parse(
        rentalsJson([rentalJson(id: 1, state: 'submitted')]),
      );

      final request = response.requests.single;
      expect(request.id, 1);
      expect(request.status, ParkingSlotRequestStatus.submitted);
      expect(request.status, isNot(ParkingSlotRequestStatus.active));
      expect(request.slotId, isNull);
      expect(request.slotName, isNull);
      expect(request.startDate, DateTime(2026, 12, 1));
      expect(request.endDate, DateTime(2027, 3, 1));
      expect(request.durationMonths, 3);
      expect(request.monthlyFee, 150);
    });

    test('parses an active rental with its assigned slot', () {
      final response = ParkingSlotRequestsResponse.parse(
        rentalsJson([
          rentalJson(id: 2, state: 'active', slotId: 7, slotName: 'B1-A-012'),
        ]),
      );

      final request = response.requests.single;
      expect(request.status, ParkingSlotRequestStatus.active);
      expect(request.slotId, 7);
      expect(request.slotName, 'B1-A-012');
    });

    test('an empty data list is an empty response', () {
      final response = ParkingSlotRequestsResponse.parse(rentalsJson(const []));
      expect(response.requests, isEmpty);
    });

    test('a malformed rental date is rejected instead of guessed', () {
      expect(
        () => ParkingSlotRequestsResponse.parse(
          rentalsJson([rentalJson(startDate: 'not-a-date')]),
        ),
        throwsFormatException,
      );
    });
  });

  group('ParkingController rental list', () {
    test('loads the list and clears the loading flag', () async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalResponse = ParkingSlotRequestsResponse.parse(
          rentalsJson([rentalJson(id: 1), rentalJson(id: 2)]),
        );
      final controller = _controller(remote);

      await controller.loadRentalRequests();

      expect(remote.rentalCalls, 1);
      expect(controller.rentalRequests.length, 2);
      expect(controller.isRentalRequestsLoading.value, isFalse);
      expect(controller.rentalRequestsError.value, isNull);
    });

    test('an empty response is an empty state, not an error', () async {
      final remote = FakeParkingRemoteDataSource();
      final controller = _controller(remote);

      await controller.loadRentalRequests();

      expect(controller.rentalRequests, isEmpty);
      expect(controller.rentalRequestsError.value, isNull);
    });

    test('a failed refresh keeps the previously loaded list', () async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalResponse = ParkingSlotRequestsResponse.parse(
          rentalsJson([rentalJson(id: 1)]),
        );
      final controller = _controller(remote);
      await controller.loadRentalRequests();

      remote.rentalError = const ApiException(
        'No connection. Check your network and try again.',
        kind: ApiFailureKind.network,
      );
      await controller.loadRentalRequests();

      expect(controller.rentalRequests.length, 1);
      expect(controller.rentalRequestsError.value, isNotNull);
      expect(controller.isRentalRequestsLoading.value, isFalse);
    });

    test('a second call reuses the in-flight request', () async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalPending = Completer<ParkingSlotRequestsResponse>();
      final controller = _controller(remote);

      final first = controller.loadRentalRequests();
      final second = controller.loadRentalRequests();

      expect(remote.rentalCalls, 1);
      expect(controller.isRentalRequestsLoading.value, isTrue);

      remote.rentalPending!.complete(
        const ParkingSlotRequestsResponse(requests: []),
      );
      await Future.wait([first, second]);

      expect(controller.isRentalRequestsLoading.value, isFalse);
    });

    test('a successful submission refreshes the rental list', () async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalResponse = ParkingSlotRequestsResponse.parse(
          rentalsJson([rentalJson(id: 9, state: 'submitted')]),
        );
      final controller = _controller(remote);

      final created = await controller.submitSlotRequest(
        durationInMonths: 2,
        preferredStartDate: DateTime.now().add(const Duration(days: 1)),
      );

      expect(created, isNotNull);
      expect(remote.rentalCalls, 1);
      expect(controller.rentalRequests.single.id, 9);
    });
  });

  group('Parking page rental section', () {
    testWidgets('renders submitted and active rentals with real details', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalResponse = ParkingSlotRequestsResponse.parse(
          rentalsJson([
            rentalJson(id: 1, state: 'submitted', name: 'Monthly parking'),
            rentalJson(
              id: 2,
              state: 'active',
              name: 'Monthly parking',
              slotId: 7,
              slotName: 'B1-A-012',
              durationMonths: 6,
              monthlyFee: 200,
            ),
          ]),
        );

      await _pumpParkingPage(tester, remote);

      expect(find.byKey(const Key('rental-requests-section')), findsOneWidget);
      expect(find.text('Monthly rental'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      // The slot is shown only for the active rental.
      final activeCard = find.byKey(const Key('rental-request-card-2'));
      final submittedCard = find.byKey(const Key('rental-request-card-1'));
      expect(
        find.descendant(of: activeCard, matching: find.text('B1-A-012')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: submittedCard, matching: find.text('B1-A-012')),
        findsNothing,
      );
      expect(find.text('6 months'), findsOneWidget);
      expect(find.text('Monthly fee 200'), findsOneWidget);
      expect(find.byKey(const Key('rental-request-card-1')), findsOneWidget);
      expect(find.byKey(const Key('rental-request-card-2')), findsOneWidget);
    });

    testWidgets('shows the empty state when there are no rentals', (
      tester,
    ) async {
      await _pumpParkingPage(tester, FakeParkingRemoteDataSource());

      expect(find.text('No rental requests yet'), findsOneWidget);
    });

    testWidgets('the rental card lays out at the maximum font size', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (context, _) => MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(size: Size(320, 800)),
              child: AppFontSizeScope(
                fontSize: AppFontSizes.max,
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: RentalRequestCard(
                      request: ParkingSlotRequest.fromJson(
                        rentalJson(
                          state: 'active',
                          name: 'Monthly parking',
                          slotName: 'B1-A-012',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed load shows a retry that reloads the section', (
      tester,
    ) async {
      final remote = FakeParkingRemoteDataSource()
        ..rentalError = const ApiException(
          'No connection. Check your network and try again.',
          kind: ApiFailureKind.network,
        );

      await _pumpParkingPage(tester, remote);

      expect(find.text('Unable to load rental requests'), findsOneWidget);

      remote.rentalError = null;
      remote.rentalResponse = ParkingSlotRequestsResponse.parse(
        rentalsJson([rentalJson(id: 3)]),
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('rental-request-card-3')), findsOneWidget);
    });
  });
}
