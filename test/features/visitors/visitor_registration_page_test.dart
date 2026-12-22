import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/routes/app_routes.dart';
import 'package:test/core/models/visitor_parking_slot.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/features/visitors/data/repositories/parking_visitor_repository_impl.dart';
import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_parking_request.dart';
import 'package:test/features/visitors/domain/entities/visitor_registration.dart';
import 'package:test/features/visitors/domain/usecases/parking_visitor_usecases.dart';
import 'package:test/features/visitors/presentation/controllers/parking_visitor_controller.dart';
import 'package:test/features/visitors/presentation/pages/register_visitor_page.dart';

import '../parking/support/parking_test_support.dart';

Future<FakeParkingRemoteDataSource> pumpRegisterPage(
  WidgetTester tester, {
  DateTime? now,
}) async {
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
        home: RegisterVisitorPage(now: now == null ? null : () => now),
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

Future<void> pickTime(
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

double dateCardOpacity(WidgetTester tester, Key key) {
  return tester
      .widget<Opacity>(
        find.descendant(of: find.byKey(key), matching: find.byType(Opacity)).first,
      )
      .opacity;
}

/// Turns the vehicle toggle on and lets the 300 ms availability debounce run.
Future<void> enableVehicle(WidgetTester tester) async {
  await scrollTo(tester, const Key('visitor-has-vehicle'));
  await tester.tap(find.byKey(const Key('visitor-has-vehicle')));
  await tester.pump(const Duration(milliseconds: 350));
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
    await enableVehicle(tester);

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

  testWidgets('a vehicle visitor cannot submit without a slot', (
    tester,
  ) async {
    final remote = await pumpRegisterPage(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );
    await enableVehicle(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-plate-field')),
      'YGN-1234',
    );

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(find.text('Select an available parking slot.'), findsOneWidget);
    expect(remote.registrationCalls, 0);
  });

  testWidgets('the selected slot is submitted once and shown', (tester) async {
    final remote = await pumpRegisterPage(tester);
    remote.availableSlotsResponse = const AvailableSlotsResponse(
      items: [ParkingSlot(id: 9, code: 'P-01')],
      page: 1,
      limit: 20,
      total: 1,
    );
    remote.registrationResponse = VisitorRegistrationResponse(
      visitor: const VisitorSummary(
        id: 5,
        name: 'Aung Aung',
        stateValue: 'submitted',
      ),
      request: const VisitorParkingRequest(
        id: 21,
        stateValue: 'allotted',
        slot: 'P-01',
      ),
    );

    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );
    await enableVehicle(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-plate-field')),
      'YGN-1234',
    );
    await scrollTo(tester, const Key('parking-slot-field'));
    // The full slot list is not rendered inline.
    expect(find.byKey(const Key('parking-slot-option-9')), findsNothing);
    await tester.tap(find.byKey(const Key('parking-slot-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parking-slot-option-9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('parking-slot-confirm')));
    await tester.pumpAndSettle();

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(remote.registrationCalls, 1);
    expect(remote.registrations.single.toJson()['slot_id'], 9);
    // Availability was requested in dates mode for the chosen window.
    final query = remote.slotQueries.last;
    expect(query.isRequestMode, isFalse);
    expect(query.visitFrom, isNotNull);
    expect(query.visitTo, isNotNull);
    expect(query.visitTo!.isAfter(query.visitFrom!), isTrue);
    expect(find.text('Parking slot P-01 is assigned.'), findsOneWidget);
    // Submitted is hidden and never relabelled to Confirmed.
    expect(find.text('Submitted'), findsNothing);
    expect(find.text('Confirmed'), findsNothing);

    await tester.tap(find.text('View visitor'));
    await tester.pumpAndSettle();

    expect(find.text('detail-marker'), findsOneWidget);
  });

  testWidgets('the form is locked while registration is in flight', (
    tester,
  ) async {
    final remote = await pumpRegisterPage(tester);
    remote.registrationPending = Completer<VisitorRegistrationResponse>();
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pump();

    expect(find.text('Registering…'), findsOneWidget);
    expect(remote.registrationCalls, 1);

    // A second tap is ignored: the action is disabled and the controller
    // also guards the in-flight call.
    await tester.tap(
      find.byKey(const Key('submit-visitor')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(remote.registrationCalls, 1);

    remote.registrationPending!.complete(remote.registrationResponse);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View visitor'));
    await tester.pumpAndSettle();
  });

  testWidgets('a registration failure never shows a success sheet', (
    tester,
  ) async {
    final remote = await pumpRegisterPage(tester);
    remote.registrationError = const ApiException(
      'You have overdue invoices.',
      kind: ApiFailureKind.server,
      statusCode: 409,
    );
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(remote.registrationCalls, 1);
    expect(find.text('You have overdue invoices.'), findsOneWidget);
    expect(find.text('Visitor registered'), findsNothing);
    expect(find.text('Visitor registered - parking not confirmed'), findsNothing);
  });

  testWidgets('registers a non-vehicle visitor without loading slots', (
    tester,
  ) async {
    final remote = await pumpRegisterPage(tester);
    await tester.enterText(
      find.byKey(const Key('visitor-name-field')),
      'Aung Aung',
    );

    await scrollTo(tester, const Key('submit-visitor'));
    await tester.tap(find.byKey(const Key('submit-visitor')));
    await tester.pumpAndSettle();

    expect(remote.registrationCalls, 1);
    expect(remote.slotQueries, isEmpty);
    expect(remote.registrations.single.hasVehicle, isFalse);
    expect(
      remote.registrations.single.toJson().containsKey('slot_id'),
      isFalse,
    );

    await tester.tap(find.text('View visitor'));
    await tester.pumpAndSettle();
  });

  testWidgets('hides vehicle fields until the toggle is on', (tester) async {
    await pumpRegisterPage(tester);

    expect(find.byKey(const Key('visitor-plate-field')), findsNothing);
    expect(find.byKey(const Key('visitor-vehicle-brand-field')), findsNothing);

    await enableVehicle(tester);

    expect(find.byKey(const Key('visitor-plate-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-brand-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-model-field')), findsOneWidget);
    expect(find.byKey(const Key('visitor-vehicle-color-field')), findsOneWidget);
  });

  testWidgets('past arrival dates are disabled', (tester) async {
    // 10:00 in Asia/Yangon.
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    await pumpRegisterPage(tester, now: now);
    await scrollTo(tester, const Key('visitor-arrival-date-scroll'));

    expect(
      dateCardOpacity(
        tester,
        const Key('visitor-arrival-date-2026-12-21'),
      ),
      0.5,
    );
    expect(
      dateCardOpacity(
        tester,
        const Key('visitor-arrival-date-2026-12-22'),
      ),
      1.0,
    );
  });

  testWidgets('a past arrival time is rejected', (tester) async {
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    await pumpRegisterPage(tester, now: now);

    await scrollTo(tester, const Key('visitor-arrival-time'));
    await pickTime(
      tester,
      const Key('visitor-arrival-time'),
      hour: 9,
      minute: 0,
      period: 'AM',
    );

    expect(find.text('Arrival time cannot be in the past.'), findsOneWidget);
  });

  testWidgets('changing arrival clears an invalid departure', (tester) async {
    final now = DateTime.utc(2026, 12, 22, 3, 30);
    await pumpRegisterPage(tester, now: now);
    await scrollTo(tester, const Key('visitor-arrival-date-scroll'));

    final tomorrowCard = find.byKey(
      const Key('visitor-arrival-date-2026-12-23'),
    );
    if (tomorrowCard.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        tomorrowCard,
        120,
        scrollable: find.descendant(
          of: find.byKey(const Key('visitor-arrival-date-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
    }
    await tester.ensureVisible(tomorrowCard);
    await tester.pumpAndSettle();
    await tester.tap(tomorrowCard);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('visitor-schedule-error')), findsOneWidget);
    expect(
      find.text('Expected departure must be after arrival.'),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('visitor-departure-time')),
        matching: find.text('Select time'),
      ),
      findsOneWidget,
    );
  });
}
