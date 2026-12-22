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
import 'package:test/features/parking/domain/entities/parking_slot.dart';
import 'package:test/features/parking/domain/entities/parking_visitor.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_form_page.dart';

import 'support/parking_test_support.dart';

Future<FakeParkingRemoteDataSource> _pumpGuestParkingForm(
  WidgetTester tester, {
  FakeParkingRemoteDataSource? remote,
  Size size = const Size(390, 3200),
  ThemeData? theme,
  double textScale = 1.0,
  Locale? locale,
  DateTime? now,
  FakeViewPadding padding = FakeViewPadding.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = padding;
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
            child: GuestParkingFormPage(
              now: now == null ? null : () => now,
            ),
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
  // scrollUntilVisible can stop with the card half-clipped at the edge.
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<double> _dateCardOpacity(
  WidgetTester tester,
  String prefix,
  DateTime date,
) async {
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
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  return tester
      .widget<Opacity>(
        find.descendant(of: find.byKey(key), matching: find.byType(Opacity)).first,
      )
      .opacity;
}

bool _dateCardSelected(
  WidgetTester tester,
  String prefix,
  DateTime date,
) {
  final key = Key(
    '$prefix-date-${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}',
  );
  final semantics = tester
      .widgetList<Semantics>(
        find.descendant(of: find.byKey(key), matching: find.byType(Semantics)),
      )
      .first;
  return semantics.properties.selected ?? false;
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

/// Picks tomorrow 9:00 AM - 6:00 PM, always in the future.
Future<void> _pickScheduleDefaults(WidgetTester tester) async {
  final visitDay = DateTime.now().add(const Duration(days: 1));
  await _pickDateCard(tester, 'guest-arrival', visitDay);
  await _pickTime(
    tester,
    const Key('guest-arrival-time'),
    hour: 9,
    minute: 0,
    period: 'AM',
  );
  await _pickDateCard(tester, 'guest-departure', visitDay);
  await _pickTime(
    tester,
    const Key('guest-departure-time'),
    hour: 6,
    minute: 0,
    period: 'PM',
  );
  await tester.pumpAndSettle();
}

Future<void> _selectSlotFromSheet(
  WidgetTester tester,
  String code,
) async {
  await tester.tap(find.byKey(const Key('parking-slot-field')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(code));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('parking-slot-confirm')));
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredFields(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('guest-visitor-name')),
    'Ko Aung',
  );
  await tester.enterText(find.byKey(const Key('guest-plate')), 'ygn-5678');
  await tester.enterText(
    find.byKey(const Key('guest-vehicle-model')),
    '  Toyota Prius  ',
  );
  await tester.pump();
}

ParkingSlot _buildSlot({int id = 9, String code = 'B1-V-003'}) =>
    ParkingSlot.fromJson({'id': id, 'code': code});

AvailableSlotsResponse _slotsWith(ParkingSlot slot) => AvailableSlotsResponse(
  items: [slot],
  page: 1,
  limit: 20,
  total: 1,
);

void main() {
  testWidgets('the parking schedule appears before vehicle information', (
    tester,
  ) async {
    // Tall enough for both sections to be built by the lazy ListView.
    await _pumpGuestParkingForm(tester, size: const Size(390, 1600));

    final schedule = tester.getTopLeft(find.text('Parking schedule')).dy;
    final vehicle = tester.getTopLeft(find.text('Vehicle information')).dy;

    expect(schedule, lessThan(vehicle));
  });

  testWidgets('arrival and departure date strips are visible on open', (
    tester,
  ) async {
    await _pumpGuestParkingForm(
      tester,
      size: const Size(390, 844),
      padding: const FakeViewPadding(top: 47, bottom: 34),
    );

    final arrival = find.byKey(const Key('guest-arrival-date-scroll'));
    final departure = find.byKey(const Key('guest-departure-date-scroll'));
    expect(arrival, findsOneWidget);
    expect(departure, findsOneWidget);
    expect(tester.getBottomRight(arrival).dy, lessThanOrEqualTo(844));
    expect(tester.getBottomRight(departure).dy, lessThanOrEqualTo(844));
  });

  testWidgets('arrival and departure default to today', (tester) async {
    final now = DateTime.utc(2026, 12, 22, 3, 30); // 10:00 Asia/Yangon
    final today = DateTime(2026, 12, 22);
    await _pumpGuestParkingForm(tester, now: now);

    expect(_dateCardSelected(tester, 'guest-arrival', today), isTrue);
    expect(_dateCardSelected(tester, 'guest-departure', today), isTrue);
  });

  testWidgets('either default date can still be changed', (tester) async {
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    final tomorrow = DateTime(2026, 12, 23);
    await _pumpGuestParkingForm(tester, now: now);

    await _pickDateCard(tester, 'guest-arrival', tomorrow, from: now);
    expect(_dateCardSelected(tester, 'guest-arrival', tomorrow), isTrue);

    await _pickDateCard(tester, 'guest-departure', tomorrow, from: now);
    expect(_dateCardSelected(tester, 'guest-departure', tomorrow), isTrue);
  });

  testWidgets('renders the registration sections and no slot selection', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);

    expect(find.text('Visitor information'), findsOneWidget);
    expect(find.text('Vehicle information'), findsOneWidget);
    expect(find.text('Parking schedule'), findsOneWidget);
    // The vehicle-types API and its dropdown are gone.
    expect(find.text('Vehicle Type'), findsNothing);
    expect(find.byKey(const Key('guest-vehicle-type')), findsNothing);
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
    expect(remote.registrations.single.vehicleTypeCode, isNull);
    expect(remote.registrations.single.vehicleModel, isNull);
    final json = remote.registrations.single.toJson();
    expect(json.containsKey('vehicle_type'), isFalse);
    expect(json.containsKey('vehicle_model'), isFalse);
    // No parking request for a visitor without a vehicle.
    expect(find.text('Parking request'), findsNothing);
  });

  testWidgets('time picker handles AM/PM and formats the field', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);
    await _pickDateCard(
      tester,
      'guest-arrival',
      DateTime.now().add(const Duration(days: 1)),
    );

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
    final visitDay = DateTime.now().add(const Duration(days: 1));

    await _pickDateCard(tester, 'guest-arrival', visitDay);
    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'PM',
    );
    await _pickDateCard(tester, 'guest-departure', visitDay);
    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 8,
      minute: 0,
      period: 'AM',
    );

    // The invalid departure time is rejected and the dependent selection is
    // cleared, so the message is shown by the form rather than the preview.
    expect(find.text('Expected departure must be after arrival.'), findsOneWidget);
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('cross-midnight schedule shows the duration', (tester) async {
    await _pumpGuestParkingForm(tester);
    final visitDay = DateTime.now().add(const Duration(days: 1));

    await _pickDateCard(tester, 'guest-arrival', visitDay);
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
      visitDay.add(const Duration(days: 1)),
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
    remote.availableSlotsResponse = _slotsWith(_buildSlot());

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);
    await _selectSlotFromSheet(tester, 'B1-V-003');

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
    // The vehicle-type catalogue is gone, so no type code is produced by the UI.
    expect(body.vehicleTypeCode, isNull);
    expect(body.toJson().containsKey('vehicle_type'), isFalse);
    expect(body.vehicleModel, 'Toyota Prius');
    expect(body.toJson()['vehicle_model'], 'Toyota Prius');

    expect(find.text('Visitor registered'), findsOneWidget);
    expect(find.text('Parking request'), findsOneWidget);
    expect(find.text('#21'), findsOneWidget);
    expect(find.text('Not assigned yet'), findsOneWidget);
    expect(find.byKey(const Key('guest-registration-done')), findsOneWidget);

    await tester.tap(find.byKey(const Key('guest-registration-done')));
    await tester.pumpAndSettle();
    expect(find.text('Visitor registered'), findsNothing);
  });

  testWidgets('the optional slot is submitted when selected', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..availableSlotsResponse = _slotsWith(_buildSlot());
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);

    await _selectSlotFromSheet(tester, 'B1-V-003');

    await tester.tap(find.byKey(const Key('guest-parking-submit')));
    await tester.pumpAndSettle();

    expect(remote.registrations.single.slotId, 9);
    expect(remote.registrations.single.toJson()['slot_id'], 9);
  });

  testWidgets('changing the schedule clears the selected slot', (
    tester,
  ) async {
    final remote = FakeParkingRemoteDataSource()
      ..availableSlotsResponse = _slotsWith(_buildSlot());
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);

    await _selectSlotFromSheet(tester, 'B1-V-003');

    // Any part of the schedule changing invalidates the choice.
    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 7,
      minute: 0,
      period: 'PM',
    );
    await tester.pumpAndSettle();

    expect(find.text('Select Parking Slot'), findsOneWidget);
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('a slot conflict clears the selection and refreshes slots', (
    tester,
  ) async {
    final remote = FakeParkingRemoteDataSource()
      ..availableSlotsResponse = _slotsWith(_buildSlot())
      ..registrationError = const ApiException(
        'SLOT_TAKEN: the selected slot is no longer available.',
        kind: ApiFailureKind.server,
        statusCode: 409,
      );
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);
    await _selectSlotFromSheet(tester, 'B1-V-003');
    final callsBefore = remote.slotsCalls;

    await tester.tap(find.byKey(const Key('guest-parking-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('SLOT_TAKEN'), findsOneWidget);
    expect(remote.slotsCalls, greaterThan(callsBefore));
    // The form inputs are preserved.
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('guest-visitor-name')))
          .controller
          ?.text,
      'Ko Aung',
    );
  });

  testWidgets('registration failure shows the backend message', (tester) async {
    final remote = FakeParkingRemoteDataSource()
      ..availableSlotsResponse = _slotsWith(_buildSlot())
      ..registrationError = const ApiException(
        'An active parking request already exists.',
        kind: ApiFailureKind.server,
        statusCode: 409,
      );
    await _pumpGuestParkingForm(tester, remote: remote);

    await _pickScheduleDefaults(tester);
    await _fillRequiredFields(tester);
    await _selectSlotFromSheet(tester, 'B1-V-003');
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

  group('past date and time', () {
    // 10:00 in Asia/Yangon.
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    final today = DateTime(2026, 12, 22);
    final yesterday = DateTime(2026, 12, 21);
    final tomorrow = DateTime(2026, 12, 23);

    testWidgets('past arrival dates are disabled', (tester) async {
      await _pumpGuestParkingForm(tester, now: now);

      expect(await _dateCardOpacity(tester, 'guest-arrival', yesterday), 0.5);
      expect(await _dateCardOpacity(tester, 'guest-departure', today), 1.0);
    });

    testWidgets('a past arrival time is rejected', (tester) async {
      await _pumpGuestParkingForm(tester, now: now);
      await _pickDateCard(tester, 'guest-arrival', today, from: now);
      await _pickTime(
        tester,
        const Key('guest-arrival-time'),
        hour: 9,
        minute: 0,
        period: 'AM',
      );

      expect(find.text('Arrival time cannot be in the past.'), findsWidgets);
      expect(_submitAction(tester).onPressed, isNull);
    });

    testWidgets('departure must be later than arrival', (tester) async {
      await _pumpGuestParkingForm(tester, now: now);
      await _pickDateCard(tester, 'guest-arrival', today, from: now);
      await _pickTime(
        tester,
        const Key('guest-arrival-time'),
        hour: 11,
        minute: 0,
        period: 'AM',
      );
      await _pickDateCard(tester, 'guest-departure', today, from: now);
      await _pickTime(
        tester,
        const Key('guest-departure-time'),
        hour: 10,
        minute: 0,
        period: 'AM',
      );

      expect(
        find.text('Expected departure must be after arrival.'),
        findsWidgets,
      );
      expect(_submitAction(tester).onPressed, isNull);
    });

    testWidgets('changing arrival clears an invalid departure', (
      tester,
    ) async {
      await _pumpGuestParkingForm(tester, now: now);
      await _pickDateCard(tester, 'guest-arrival', today, from: now);
      await _pickTime(
        tester,
        const Key('guest-arrival-time'),
        hour: 11,
        minute: 0,
        period: 'AM',
      );
      await _pickDateCard(tester, 'guest-departure', today, from: now);
      await _pickTime(
        tester,
        const Key('guest-departure-time'),
        hour: 12,
        minute: 0,
        period: 'PM',
      );

      await _pickDateCard(tester, 'guest-arrival', tomorrow, from: now);

      expect(
        find.descendant(
          of: find.byKey(const Key('guest-departure-time')),
          matching: find.text('Select time'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Expected departure must be after arrival.'),
        findsWidgets,
      );
    });
  });

  testWidgets('renders under the Burmese locale', (tester) async {
    await _pumpGuestParkingForm(tester, locale: const Locale('my'));

    expect(tester.takeException(), isNull);
    expect(find.text('Phone Number (ရွေးချယ်နိုင်သည်)'), findsOneWidget);
  });
}
