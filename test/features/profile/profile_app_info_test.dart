import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:test/core/config/app_environment.dart';
import 'package:test/features/profile/presentation/controllers/profile_controller.dart';
import 'package:test/features/profile/presentation/pages/profile_page.dart';
import 'package:test/features/session/presentation/controllers/session_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppEnvironment', () {
    test('is null when no flavor is configured', () {
      expect(AppEnvironment.currentOrNull, isNull);
    });

    test('labels the flavors for display', () {
      expect(AppEnvironment.dev.displayName, 'Development');
      expect(AppEnvironment.prod.displayName, 'Production');
    });
  });

  group('ProfileController app info', () {
    setUp(() {
      PackageInfo.setMockInitialValues(
        appName: 'Condo Residents',
        packageName: 'com.asiamatrix.matrixcondo',
        version: '9.8.7',
        buildNumber: '42',
        buildSignature: '',
      );
    });

    test('reads version and build number from the installed package', () async {
      final controller = ProfileController(SessionController());
      addTearDown(controller.onClose);

      controller.onInit();
      await pumpEventQueue();

      expect(controller.appVersion.value, '9.8.7');
      expect(controller.buildNumber.value, '42');
      expect(controller.environment.value, isNull);
    });

    test('reflects changed metadata instead of hardcoded values', () async {
      PackageInfo.setMockInitialValues(
        appName: 'Condo Residents',
        packageName: 'com.asiamatrix.matrixcondo',
        version: '1.2.0',
        buildNumber: '3',
        buildSignature: '',
      );
      final controller = ProfileController(SessionController());
      addTearDown(controller.onClose);

      controller.onInit();
      await pumpEventQueue();

      expect(controller.appVersion.value, '1.2.0');
      expect(controller.buildNumber.value, '3');
    });

    test('keeps the rows empty when metadata is unavailable', () async {
      final controller = ProfileController(
        SessionController(),
        packageInfoLoader: () =>
            Future<PackageInfo>.error(UnsupportedError('no package info')),
      );
      addTearDown(controller.onClose);

      controller.onInit();
      await pumpEventQueue();

      expect(controller.appVersion.value, isNull);
      expect(controller.buildNumber.value, isNull);
    });
  });

  group('AppInfoCard', () {
    testWidgets('shows the installed version and build number', (tester) async {
      await _pumpAppInfoCard(
        tester,
        const AppInfoCard(version: '9.8.7', buildNumber: '42'),
      );

      expect(find.text('App'), findsOneWidget);
      expect(find.text('App version'), findsOneWidget);
      expect(find.text('9.8.7'), findsOneWidget);
      expect(find.text('Build number'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      // No flavor is configured in the test process, so the row is hidden.
      expect(find.text('Environment'), findsNothing);
    });

    testWidgets('shows the environment when the flavor provides one', (
      tester,
    ) async {
      await _pumpAppInfoCard(
        tester,
        const AppInfoCard(
          version: '9.8.7',
          buildNumber: '42',
          environment: AppEnvironment.dev,
        ),
      );

      expect(find.text('Environment'), findsOneWidget);
      expect(find.text('Development'), findsOneWidget);
    });

    testWidgets('falls back to em dashes when metadata is missing', (
      tester,
    ) async {
      await _pumpAppInfoCard(
        tester,
        const AppInfoCard(version: null, buildNumber: null),
      );

      expect(find.text('—'), findsNWidgets(2));
    });
  });
}

Future<void> _pumpAppInfoCard(WidgetTester tester, Widget card) async {
  tester.view.physicalSize = const Size(1000, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  await tester.pumpWidget(
    GetMaterialApp(
      home: ScreenUtilInit(
        designSize: const Size(1000, 1200),
        builder: (context, _) => card,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
