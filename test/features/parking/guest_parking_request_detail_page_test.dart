import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/core/widgets/app_section.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_request_detail_page.dart';

import 'support/parking_test_support.dart';

Future<FakeParkingRemoteDataSource> pumpDetailPage(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  int requestId = 21,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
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
        home: GuestParkingRequestDetailPage(requestId: requestId),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return remoteDataSource;
}

String? rowValue(WidgetTester tester, String label) {
  return tester
      .widgetList<AppLabelValueRow>(find.byType(AppLabelValueRow))
      .firstWhere((row) => row.label == label)
      .value;
}

void main() {
  testWidgets('renders every available detail field', (tester) async {
    await pumpDetailPage(tester);

    expect(rowValue(tester, 'Visitor name'), 'Aung Aung');
    expect(find.text('Alex Johnson'), findsOneWidget);
    expect(find.text('Tower A - 1001'), findsOneWidget);
    expect(find.text('Tower A'), findsOneWidget);
    expect(find.text('YGN-1234'), findsOneWidget);
    expect(find.text('P-01'), findsOneWidget);
    expect(find.text('Basement 1'), findsOneWidget);
    expect(find.text('Resident Zone A'), findsOneWidget);
    expect(find.text('Expected arrival'), findsOneWidget);
    expect(find.text('Expected departure'), findsOneWidget);
    expect(find.text('Not checked in'), findsOneWidget);
    expect(find.text('Not checked out'), findsOneWidget);
    expect(find.text('4 h'), findsOneWidget);
  });

  testWidgets('a null balance is not displayed as zero', (tester) async {
    await pumpDetailPage(tester);

    expect(rowValue(tester, 'Balance'), 'Not posted yet');
    expect(rowValue(tester, 'Balance'), isNot('0.00'));
  });

  testWidgets('a posted balance is displayed', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..detailsResponse = GuestParkingRequestDetails.fromJson(
        guestRequestDetailsJson(balance: 25.5),
      );
    await pumpDetailPage(tester, remote: remote);

    expect(rowValue(tester, 'Balance'), '25.50');
  });

  testWidgets('the pass action is hidden without pass_url', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..detailsResponse = GuestParkingRequestDetails.fromJson(
        guestRequestDetailsJson(passUrl: null),
      );
    await pumpDetailPage(tester, remote: remote);

    expect(find.byKey(const Key('guest-request-pass')), findsNothing);
  });

  testWidgets('the pass action is shown when pass_url exists', (tester) async {
    await pumpDetailPage(tester);

    expect(find.byKey(const Key('guest-request-pass')), findsOneWidget);
  });

  testWidgets('can_cancel controls the cancel action', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..detailsResponse = GuestParkingRequestDetails.fromJson(
        guestRequestDetailsJson(canCancel: false),
      );
    await pumpDetailPage(tester, remote: remote);

    expect(find.byKey(const Key('guest-request-cancel')), findsNothing);
  });

  testWidgets('a cancellable request shows the cancel action', (tester) async {
    await pumpDetailPage(tester);

    expect(find.byKey(const Key('guest-request-cancel')), findsOneWidget);
  });

  testWidgets('shows an error with retry', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..detailsError = const ApiException(
        'Request not found.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      );

    await pumpDetailPage(tester, remote: remote);

    expect(find.text('Unable to load this request'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    remote.detailsError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Aung Aung'), findsWidgets);
  });
}
