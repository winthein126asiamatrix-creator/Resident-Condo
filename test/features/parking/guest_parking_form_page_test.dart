import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/localization/app_translations.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/widgets/app_primary_action.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/entities/parking_visitor.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_form_page.dart';

import 'support/parking_test_support.dart';

Future<FakeParkingRemoteDataSource> _pumpGuestParkingForm(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  Size size = const Size(390, 2400),
  ThemeData? theme,
  double textScale = 1.0,
  Locale? locale,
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
          ParkingLocalDataSource(guestParkingReservations: const []),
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
        locale: locale ?? const Locale('en'),
        translations: AppTranslations(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: const GuestParkingFormPage(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return remoteDataSource;
}

AppPrimaryAction _submitAction(WidgetTester tester) {
  return tester.widget<AppPrimaryAction>(
    find.byKey(const Key('guest-parking-submit')),
  );
}

/// Taps a day card, navigating the month header first when needed.
Future<void> _pickDateCard(
  WidgetTester tester,
  String prefix,
  DateTime date, {
  DateTime? from,
}) async {
  final origin = from ?? DateTime.now();
  var month = DateTime(origin.year, origin.month);
  final target = DateTime(date.year, date.month);
  while (month.isBefore(target)) {
    await tester.tap(find.byKey(Key('$prefix-next-month')));
    await tester.pumpAndSettle();
    month = DateTime(month.year, month.month + 1);
  }
  while (month.isAfter(target)) {
    await tester.tap(find.byKey(Key('$prefix-prev-month')));
    await tester.pumpAndSettle();
    month = DateTime(month.year, month.month - 1);
  }
  final key = Key(
    '$prefix-date-${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}',
  );
  await tester.scrollUntilVisible(
    find.byKey(key),
    120,
    scrollable: find.descendant(
      of: find.byKey(Key('$prefix-date-scroll')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _pickTime(
  WidgetTester tester,
  Key key, {
  required int hour,
  required int minute,
  required String period,
}) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();

  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();

  final dialog = find.byType(TimePickerDialog);
  final fields = find.descendant(of: dialog, matching: find.byType(TextField));
  await tester.enterText(fields.at(0), '$hour');
  await tester.enterText(fields.at(1), '$minute');
  await tester.tap(find.descendant(of: dialog, matching: find.text(period)));
  await tester.pumpAndSettle();

  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Picks today 9:00 AM - 6:00 PM.
Future<void> _pickScheduleDefaults(WidgetTester tester) async {
  final today = DateTime.now();
  await _pickDateCard(tester, 'guest-arrival', today);
  await _pickTime(
    tester,
    const Key('guest-arrival-time'),
    hour: 9,
    minute: 0,
    period: 'AM',
  );
  await _pickDateCard(tester, 'guest-departure', today);
  await _pickTime(
    tester,
    const Key('guest-departure-time'),
    hour: 6,
    minute: 0,
    period: 'PM',
  );
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredFields(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('guest-visitor-name')),
    'Ko Aung',
  );
  await tester.enterText(find.byKey(const Key('guest-plate')), 'ygn-5678');
  await _selectVehicleType(tester, 'Sedan (Saloon)');
  await tester.pump();
}

Future<void> _selectVehicleType(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const Key('guest-vehicle-type')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders the registration sections and no slot selection', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);

    expect(find.text('Visitor information'), findsOneWidget);
    expect(find.text('Vehicle information'), findsOneWidget);
    expect(find.text('Parking schedule'), findsOneWidget);
    expect(find.text('Parking spot selection'), findsNothing);
    expect(find.text('Reservation summary'), findsNothing);
    expect(find.text('Register visitor'), findsOneWidget);
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('optional fields use the localized suffix', (tester) async {
    await _pumpGuestParkingForm(tester);

    expect(find.text('Phone Number (optional)'), findsOneWidget);
    expect(find.text('Note (optional)'), findsOneWidget);
    expect(find.text('Vehicle Colour (optional)'), findsOneWidget);
  });

  testWidgets('the vehicle toggle hides and clears vehicle fields', (
    tester,
  ) async {
    final remote = await _pumpGuestParkingForm(tester);
    remote.registrationResponse = const VisitorRegistrationResponse(
      visitor: VisitorSummary(id: 9, name: 'Ko Aung'),
    );

    expect(find.byKey(const Key('guest-plate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('guest-has-vehicle-false')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('guest-plate')), findsNothing);
    expect(find.byKey(const Key('guest-vehicle-make')), findsNothing);

    await _pickScheduleDefaults(tester);
    await tester.enterText(
      find.byKey(const Key('guest-visitor-name')),
      'Ko Aung',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('guest-parking-submit')));
    await tester.pumpAndSettle();

    expect(remote.registrations.single.hasVehicle, isFalse);
    expect(remote.registrations.single.plateNumber, isNull);
    // No parking request for a visitor without a vehicle.
    expect(find.text('Parking request'), findsNothing);
  });

  testWidgets('vehicle type options come from the API', (tester) async {
    final remote = await _pumpGuestParkingForm(tester);

    expect(find.text('Vehicle Type'), findsOneWidget);
    expect(remote.vehicleTypesCalls, 1);

    await tester.tap(find.byKey(const Key('guest-vehicle-type')));
    await tester.pumpAndSettle();

    expect(find.text('Sedan (Saloon)'), findsWidgets);
    expect(find.text('SUV'), findsWidgets);
    expect(find.text('Convertible'), findsWidgets);

    await tester.tap(find.text('SUV').last);
    await tester.pumpAndSettle();

    // The localized description follows the selected code.
    expect(
      find.text(
        'High-clearance 4WD / crossover (Harrier, CR-V, Prado, Pajero)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('vehicle type field is hidden without a vehicle', (tester) async {
    await _pumpGuestParkingForm(tester);

    expect(find.text('Vehicle Type'), findsOneWidget);

    await tester.tap(find.byKey(const Key('guest-has-vehicle-false')));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle Type'), findsNothing);
  });

  testWidgets('time picker handles AM/PM and formats the field', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);

    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 30,
      period: 'PM',
    );

    expect(find.text('9:30 PM'), findsOneWidget);
  });

  testWidgets('invalid departure shows an inline error', (tester) async {
    await _pumpGuestParkingForm(tester);

    await _pickDateCard(tester, 'guest-arrival', DateTime.now());
    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'PM',
    );
    await _pickDateCard(tester, 'guest-departure', DateTime.now());
    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 8,
      minute: 0,
      period: 'AM',
    );

    expect(find.byKey(const Key('guest-schedule-error')), findsOneWidget);
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('cross-midnight schedule shows the duration', (tester) async {
    await _pumpGuestParkingForm(tester);

    await _pickDateCard(tester, 'guest-arrival', DateTime.now());
    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'PM',
    );
    await _pickDateCard(
      tester,
      'guest-departure',
      DateTime.now().add(const Duration(days: 1)),
    );
    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 1,
      minute: 0,
      period: 'AM',
    );

    final duration = tester.widget<Text>(
      find.byKey(const Key('guest-duration-value')),
    );
    expect(duration.data, '4 h');
  });

  testWidgets('a visit longer than max_visit_hours is blocked', (tester) async {
    final remote = FakeParkingRemoteDataSource(
      response: const MyParkingResponse(
        unitId: 12,
        unit: 'Tower A - 1001',
        maxVisitHours: 2,
        allocations: [],
      ),
    );
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);

    expect(find.text('The visit cannot exceed 2 hours.'), findsWidgets);
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('inline field validation appears as the resident interacts', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);

    await tester.enterText(
      find.byKey(const Key('guest-visitor-name')),
      'Jamie',
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('guest-visitor-name')), '');
    await tester.pump();

    expect(find.text('Visitor name is required.'), findsOneWidget);
  });

  testWidgets('registers the visitor and shows the success sheet', (
    tester,
  ) async {
    final remote = await _pumpGuestParkingForm(tester);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);

    expect(_submitAction(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('guest-parking-submit')));
    await tester.pumpAndSettle();

    expect(remote.registrationCalls, 1);
    final body = remote.registrations.single;
    expect(body.name, 'Ko Aung');
    expect(body.hasVehicle, isTrue);
    expect(body.plateNumber, 'YGN-5678');
    expect(body.visitTo.isAfter(body.visitFrom), isTrue);
    expect(body.visitFrom.isUtc, isTrue);
    // vehicle_type_id is not sent until the backend contract confirms it.
    expect(body.vehicleTypeId, isNull);
    expect(body.toJson().containsKey('vehicle_type_id'), isFalse);

    expect(find.text('Visitor registered'), findsOneWidget);
    expect(find.text('Parking request'), findsOneWidget);
    expect(find.text('#21'), findsOneWidget);
    expect(find.text('Not assigned yet'), findsOneWidget);
    expect(find.byKey(const Key('guest-registration-done')), findsOneWidget);

    await tester.tap(find.byKey(const Key('guest-registration-done')));
    await tester.pumpAndSettle();
    expect(find.text('Visitor registered'), findsNothing);
  });

  testWidgets('registration failure shows the backend message', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..registrationError = const ApiException(
        'An active parking request already exists.',
        kind: ApiFailureKind.server,
        statusCode: 409,
      );
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);
    await tester.tap(find.byKey(const Key('guest-parking-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('An active parking request already exists.'),
      findsOneWidget,
    );
    expect(find.text('Visitor registered'), findsNothing);
  });

  testWidgets('renders on a narrow screen', (tester) async {
    await _pumpGuestParkingForm(tester, size: const Size(320, 2400));

    expect(tester.takeException(), isNull);
    expect(find.text('Parking schedule'), findsOneWidget);
  });

  testWidgets('renders in dark theme', (tester) async {
    await _pumpGuestParkingForm(tester, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
  });

  testWidgets('renders with text scale 2.0', (tester) async {
    await _pumpGuestParkingForm(tester, textScale: 2.0);

    expect(tester.takeException(), isNull);
    expect(find.text('Parking schedule'), findsOneWidget);
  });

  testWidgets('renders under the Chinese locale', (tester) async {
    await _pumpGuestParkingForm(tester, locale: const Locale('zh'));

    expect(tester.takeException(), isNull);
    expect(find.text('Phone Number (选填)'), findsOneWidget);
  });

  testWidgets('renders under the Burmese locale', (tester) async {
    await _pumpGuestParkingForm(tester, locale: const Locale('my'));

    expect(tester.takeException(), isNull);
    expect(find.text('Phone Number (ရွေးချယ်နိုင်သည်)'), findsOneWidget);
  });
}
