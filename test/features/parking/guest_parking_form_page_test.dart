import 'dart:async';

import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/localization/app_translations.dart';
import 'package:test/core/widgets/app_primary_action.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_reservation.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/parking/presentation/pages/guest_parking_form_page.dart';

import 'support/parking_test_support.dart';

/// Counts availability lookups so tests can prove the form coalesces them.
class _RecordingParkingRepository extends ParkingRepositoryImpl {
  _RecordingParkingRepository(super.localDataSource, super.remoteDataSource);

  int availabilityCalls = 0;

  @override
  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  }) {
    availabilityCalls++;
    return super.getAvailabilityForRange(start: start, end: end);
  }
}

/// Availability futures resolved manually by the test, to simulate a slow
/// earlier response arriving after a newer one.
class _ControlledParkingDataSource extends ParkingLocalDataSource {
  _ControlledParkingDataSource() : super(guestParkingReservations: const []);

  final List<({Completer<List<ParkingAvailabilityEntry>> completer})> requests =
      [];

  @override
  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  }) {
    final completer = Completer<List<ParkingAvailabilityEntry>>();
    requests.add((completer: completer));
    return completer.future;
  }
}

Future<void> _pumpGuestParkingForm(
  WidgetTester tester, {
  List<GuestParkingReservation>? reservations,
  _RecordingParkingRepository? repository,
  Size size = const Size(390, 2400),
  ThemeData? theme,
  double textScale = 1.0,
  Locale? locale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final parkingRepository =
      repository ??
      _RecordingParkingRepository(
        ParkingLocalDataSource(guestParkingReservations: reservations),
        FakeParkingRemoteDataSource(),
      );

  Get.put<ParkingController>(
    ParkingController(ParkingUseCases(parkingRepository)),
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
}

AppPrimaryAction _submitAction(WidgetTester tester) {
  return tester.widget<AppPrimaryAction>(
    find.byKey(const Key('guest-parking-submit')),
  );
}

/// Taps a day card, navigating the month header first when needed.
///
/// [from] is the month currently displayed by that selector.
Future<void> _pickDateCard(
  WidgetTester tester,
  String prefix,
  DateTime date, {
  DateTime? from,
}) async {
  var month = DateTime(
    (from ?? DateTime.now()).year,
    (from ?? DateTime.now()).month,
  );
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
  // Cards are built lazily; scroll the horizontal list until it is visible.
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

/// Picks a time through the Material picker's keyboard input mode, which is
/// deterministic unlike tapping positions on the dial.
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

/// Picks a time while an availability spinner may be running, so it uses only
/// fixed pumps: `pumpAndSettle` would never settle on the indeterminate
/// spinner shown during a pending availability lookup.
Future<void> _pickTimeWhileLoading(
  WidgetTester tester,
  Key key, {
  required int hour,
  required int minute,
  required String period,
}) async {
  await tester.tap(find.byKey(key));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));

  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pump();

  final dialog = find.byType(TimePickerDialog);
  final fields = find.descendant(of: dialog, matching: find.byType(TextField));
  await tester.enterText(fields.at(0), '$hour');
  await tester.enterText(fields.at(1), '$minute');
  await tester.tap(find.descendant(of: dialog, matching: find.text(period)));
  await tester.pump();

  await tester.tap(find.text('OK'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  // The debounce delay before the lookup starts.
  await tester.pump(const Duration(milliseconds: 350));
}

/// Fills the schedule with a deterministic same-day range (9:00 AM - 6:00 PM).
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
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

Future<void> _fillRequiredFields(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('guest-visitor-name')),
    'Jamie Guest',
  );
  await tester.enterText(find.byKey(const Key('guest-phone')), '555-0100');
  await tester.enterText(find.byKey(const Key('guest-vehicle-make')), 'Toyota');
  await tester.enterText(find.byKey(const Key('guest-plate')), 'abc123');
  await tester.pump();
}

GuestParkingReservation _occupiedReservation({
  required String spotId,
  required String spotLabel,
}) {
  final now = DateTime.now().toUtc();
  return GuestParkingReservation(
    id: 'occupied-$spotId',
    visitorName: 'Overstay Guest',
    phone: '555',
    vehicleMake: 'Car',
    licensePlate: 'OCC-1',
    spotId: spotId,
    spotLabel: spotLabel,
    arrivalAt: now.subtract(const Duration(days: 2)),
    expectedDepartureAt: now.subtract(const Duration(days: 1)),
    status: GuestParkingReservationStatus.checkedIn,
    checkedInAt: now.subtract(const Duration(days: 2)),
    createdAt: now.subtract(const Duration(days: 2)),
  );
}

void main() {
  testWidgets(
    'renders the required sections and hides spot selection until a schedule is set',
    (tester) async {
      await _pumpGuestParkingForm(tester);

      expect(find.text('Visitor information'), findsOneWidget);
      expect(find.text('Vehicle information'), findsOneWidget);
      expect(find.text('Parking schedule'), findsOneWidget);
      expect(find.text('Parking spot selection'), findsNothing);
      expect(find.text('Reservation summary'), findsNothing);
      expect(find.text('Reserve parking'), findsOneWidget);
      expect(_submitAction(tester).onPressed, isNull);
    },
  );

  testWidgets('arrival date card selection updates the selector', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester);

    final today = DateTime.now();
    await _pickDateCard(tester, 'guest-arrival', today);

    // The selected card is marked selected; the departure selector keeps its
    // own month state and is untouched.
    final semantics = tester.getSemantics(
      find.byKey(
        Key(
          'guest-arrival-date-${today.year.toString().padLeft(4, '0')}-'
          '${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}',
        ),
      ),
    );
    expect(semantics.flagsCollection.isSelected, Tristate.isTrue);
    expect(find.text('Expected departure'), findsOneWidget);
  });

  testWidgets('labels follow the required/optional convention', (tester) async {
    await _pumpGuestParkingForm(tester);

    // Required fields show the label only.
    expect(find.text('Visitor / Driver Name'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Vehicle Make'), findsOneWidget);
    expect(find.text('License Plate'), findsOneWidget);
    expect(find.text('Arrival Time'), findsOneWidget);
    expect(find.text('Departure Time'), findsOneWidget);

    // Optional fields append the localized suffix.
    expect(find.text('Vehicle Colour (optional)'), findsOneWidget);

    // No asterisks, "(required)" suffixes or separate indicators.
    expect(find.textContaining('*'), findsNothing);
    expect(find.textContaining('(required)'), findsNothing);
    expect(find.text('Required'), findsNothing);
    expect(find.text('Optional'), findsNothing);
  });

  testWidgets('required fields still validate after the label change', (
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
    expect(_submitAction(tester).onPressed, isNull);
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

  testWidgets(
    'invalid departure shows an inline error and hides spot selection',
    (tester) async {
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
      expect(find.text('Parking spot selection'), findsNothing);
      expect(_submitAction(tester).onPressed, isNull);
    },
  );

  testWidgets('cross-midnight schedule is valid and shows the duration', (
    tester,
  ) async {
    await _pumpGuestParkingForm(tester, reservations: const []);

    await _pickDateCard(tester, 'guest-arrival', DateTime.now());
    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'PM',
    );

    // Departure on the following day at 1:00 AM.
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await _pickDateCard(tester, 'guest-departure', tomorrow);

    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 1,
      minute: 0,
      period: 'AM',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    final duration = tester.widget<Text>(
      find.byKey(const Key('guest-duration-value')),
    );
    expect(duration.data, '4 h');
    expect(find.text('Parking spot selection'), findsOneWidget);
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

  testWidgets(
    'shows availability after a valid schedule and only allows available spots to be selected',
    (tester) async {
      await _pumpGuestParkingForm(tester, reservations: const []);

      await _pickScheduleDefaults(tester);

      expect(find.text('Parking spot selection'), findsOneWidget);
      // Both seeded guest spots are free when there are no reservations.
      expect(find.text('B2-126'), findsOneWidget);
      expect(find.text('B2-127'), findsOneWidget);
      expect(find.text('Available'), findsNWidgets(2));

      await _fillRequiredFields(tester);

      // No spot selected yet, so submission stays disabled.
      expect(_submitAction(tester).onPressed, isNull);

      await tester.tap(find.text('B2-126'));
      await tester.pumpAndSettle();

      // Summary appears and submission is enabled.
      expect(find.text('Reservation summary'), findsOneWidget);
      expect(find.text('Parking spot'), findsOneWidget);
      expect(_submitAction(tester).onPressed, isNotNull);
    },
  );

  testWidgets('occupied spots are shown but cannot be selected', (
    tester,
  ) async {
    await _pumpGuestParkingForm(
      tester,
      reservations: [
        _occupiedReservation(spotId: 'space-b2-126', spotLabel: 'B2-126'),
      ],
    );

    await _pickScheduleDefaults(tester);

    expect(find.text('B2-126'), findsOneWidget);
    expect(find.text('Occupied'), findsOneWidget);

    await tester.tap(find.text('B2-126'));
    await tester.pumpAndSettle();

    // Still no selection, so submission stays disabled.
    expect(_submitAction(tester).onPressed, isNull);
  });

  testWidgets('coalesces availability lookups for one schedule', (
    tester,
  ) async {
    final repository = _RecordingParkingRepository(
      ParkingLocalDataSource(guestParkingReservations: const []),
      FakeParkingRemoteDataSource(),
    );
    await _pumpGuestParkingForm(tester, repository: repository);

    await _pickScheduleDefaults(tester);

    // Four schedule changes produced exactly one lookup.
    expect(repository.availabilityCalls, 1);

    // Re-selecting the same departure time does not request the same range
    // again.
    await _pickTime(
      tester,
      const Key('guest-departure-time'),
      hour: 6,
      minute: 0,
      period: 'PM',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(repository.availabilityCalls, 1);
  });

  testWidgets('ignores a stale availability response', (tester) async {
    final dataSource = _ControlledParkingDataSource();
    await _pumpGuestParkingForm(
      tester,
      repository: _RecordingParkingRepository(
        dataSource,
        FakeParkingRemoteDataSource(),
      ),
    );

    // First range: after the four picks the debounced request starts. The
    // last pick uses fixed pumps because the pending lookup shows a spinner.
    await _pickDateCard(tester, 'guest-arrival', DateTime.now());
    await _pickTime(
      tester,
      const Key('guest-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'AM',
    );
    await _pickDateCard(tester, 'guest-departure', DateTime.now());
    await _pickTimeWhileLoading(
      tester,
      const Key('guest-departure-time'),
      hour: 12,
      minute: 0,
      period: 'PM',
    );
    expect(dataSource.requests.length, 1);

    // Second range starts while the first is still pending.
    await _pickTimeWhileLoading(
      tester,
      const Key('guest-departure-time'),
      hour: 2,
      minute: 0,
      period: 'PM',
    );
    expect(dataSource.requests.length, 2);

    const space = ParkingSpace(
      id: 'space-b2-126',
      slot: 'B2-126',
      level: 'Basement 2',
      type: ParkingSpaceType.guest,
      status: ParkingStatus.available,
      monthlyFee: 0,
      vehicle: '',
      licensePlate: '',
      assignedTo: '',
      isGuestBookable: true,
    );

    // Newer response: the spot is available.
    dataSource.requests[1].completer.complete(const [
      ParkingAvailabilityEntry(space: space, isAvailable: true),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Available'), findsOneWidget);

    // Older response arrives late: it must be ignored.
    dataSource.requests[0].completer.complete(const [
      ParkingAvailabilityEntry(
        space: space,
        isAvailable: false,
        unavailableReason: 'reserved',
      ),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Reserved'), findsNothing);
  });

  testWidgets(
    'creating a reservation shows the confirmation sheet with the assigned spot',
    (tester) async {
      await _pumpGuestParkingForm(tester, reservations: const []);

      await _pickScheduleDefaults(tester);
      await _fillRequiredFields(tester);

      await tester.tap(find.text('B2-126'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('guest-parking-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Reservation confirmed'), findsOneWidget);
      expect(find.text('Guest reservation'), findsOneWidget);
      expect(find.textContaining('B2-126'), findsWidgets);
      expect(find.byKey(const Key('guest-reservation-done')), findsOneWidget);

      await tester.tap(find.byKey(const Key('guest-reservation-done')));
      await tester.pumpAndSettle();
      expect(find.text('Reservation confirmed'), findsNothing);
    },
  );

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
    expect(find.text('Visitor information'), findsOneWidget);
    // The optional suffix is localized, not hardcoded English.
    expect(find.text('Vehicle Colour (选填)'), findsOneWidget);
    expect(find.text('Vehicle Colour (optional)'), findsNothing);
  });

  testWidgets('renders under the Burmese locale', (tester) async {
    await _pumpGuestParkingForm(tester, locale: const Locale('my'));

    expect(tester.takeException(), isNull);
    expect(find.text('Visitor information'), findsOneWidget);
    // The optional suffix is localized, not hardcoded English.
    expect(find.text('Vehicle Colour (ရွေးချယ်နိုင်သည်)'), findsOneWidget);
    expect(find.text('Vehicle Colour (optional)'), findsNothing);
  });
}
