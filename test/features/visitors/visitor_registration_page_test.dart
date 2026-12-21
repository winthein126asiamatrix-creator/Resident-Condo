import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/features/visitors/data/repositories/parking_visitor_repository_impl.dart';
import 'package:test/features/visitors/domain/usecases/parking_visitor_usecases.dart';
import 'package:test/features/visitors/presentation/controllers/parking_visitor_controller.dart';
import 'package:test/features/visitors/presentation/pages/register_visitor_page.dart';

import '../parking/support/parking_test_support.dart';

Future<FakeParkingRemoteDataSource> pumpRegisterPage(
  WidgetTester tester,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final remote = FakeParkingRemoteDataSource();
  Get.put<ParkingVisitorController>(
    ParkingVisitorController(
      ParkingVisitorUseCases(ParkingVisitorRepositoryImpl(remote)),
    ),
  );

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        home: const RegisterVisitorPage(),
        getPages: [
          GetPage(
            name: AppRoutes.visitorDetail,
            page: () => const Scaffold(body: Text('detail-marker')),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return remote;
}

Future<void> scrollTo(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('requires a visitor name before calling the API', (tester) async {
    final remote = await pumpRegisterPage(tester);

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(find.text('Visitor name is required.'), findsOneWidget);
    expect(remote.registrationCalls, 0);
  });

  testWidgets('requires a plate when a vehicle is declared', (tester) async {
    final remote = await pumpRegisterPage(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );

    await scrollTo(tester, const Key('visitor-has-vehicle'));
    await tester.tap(find.byKey(const Key('visitor-has-vehicle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('visitor-plate-field')), findsOneWidget);

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(
      find.text('License plate is required when a vehicle is registered.'),
      findsOneWidget,
    );
    expect(remote.registrationCalls, 0);
  });

  testWidgets('registers and opens the visitor detail', (tester) async {
    final remote = await pumpRegisterPage(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(remote.registrationCalls, 1);
    expect(remote.idempotencyKeys, hasLength(1));
    expect(remote.registrations.single.hasVehicle, isFalse);
    expect(find.text('detail-marker'), findsOneWidget);
  });

  testWidgets('hides vehicle fields until the toggle is on', (tester) async {
    await pumpRegisterPage(tester);

    expect(find.byKey(const Key('visitor-plate-field')), findsNothing);
    expect(find.byKey(const Key('visitor-vehicle-brand-field')), findsNothing);

    await scrollTo(tester, const Key('visitor-has-vehicle'));
    await tester.tap(find.byKey(const Key('visitor-has-vehicle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('visitor-plate-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-brand-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-model-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-color-field')), findsOneWidget);
  });
}
