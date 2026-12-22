import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/parking_page.dart';

import 'support/parking_test_support.dart';

void main() {
  testWidgets('opening Parking loads data and reopening refreshes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(Get.reset);

    final remote = FakeParkingRemoteDataSource();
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
        designSize: const Size(390, 2400),
        builder: (context, _) => GetMaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // A mounted listener reproduces the build-phase conflict.
                    Obx(
                      () => Text(
                        'loading:'
                        '${Get.find<ParkingController>().isGuestParkingRequestsLoading.value}',
                      ),
                    ),
                    ElevatedButton(
                      key: const Key('open-parking'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ParkingPage(),
                        ),
                      ),
                      child: const Text('Open parking'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-parking')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(remote.calls, 1);
    expect(remote.listCalls, 1);

    // Leave and reopen the page.
    Navigator.of(tester.element(find.byType(ParkingPage))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-parking')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(remote.calls, 2);
    expect(remote.listCalls, 2);
  });
}
