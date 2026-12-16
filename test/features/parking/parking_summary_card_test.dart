import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/features/parking/domain/entities/parking_summary.dart';
import 'package:test/features/parking/presentation/widgets/parking_summary_card.dart';

const summary = ParkingSummary(
  assignedSpaces: 1,
  slotRequests: 3,
  pendingSlotRequests: 1,
  guestReservations: 3,
  activeGuestReservations: 2,
);

Future<void> pumpSummaryCard(
  WidgetTester tester, {
  ParkingSummary? value,
  bool isLoading = false,
  String? errorMessage,
  ThemeData? theme,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ParkingSummaryCard(
                  summary: value,
                  isLoading: isLoading,
                  errorMessage: errorMessage,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders the summary values', (tester) async {
    await pumpSummaryCard(tester, value: summary);

    expect(find.text('Parking overview'), findsOneWidget);
    expect(find.text('Assigned spaces'), findsOneWidget);
    expect(find.text('Slot requests'), findsOneWidget);
    expect(find.text('Guest reservations'), findsOneWidget);
    expect(find.text('From your unit'), findsOneWidget);
    expect(find.text('1 pending'), findsOneWidget);
    expect(find.text('2 active'), findsOneWidget);
    expect(find.text('1 assigned'), findsOneWidget);
    // Every metric value is data driven, not hardcoded in the widget.
    expect(find.text('3'), findsNWidgets(2));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('never fabricates occupancy metrics', (tester) async {
    await pumpSummaryCard(tester, value: summary);

    expect(find.text('Occupied'), findsNothing);
    expect(find.text('Available'), findsNothing);
    expect(find.textContaining('occupan', findRichText: true), findsNothing);
  });

  testWidgets('shows placeholders while loading', (tester) async {
    await pumpSummaryCard(tester, isLoading: true);

    expect(find.text('–'), findsNWidgets(3));
    expect(find.text('Loading…'), findsNWidgets(2));
    expect(
      find.text(
        'Requests and guest data are demo until the parking API '
        'is connected.',
      ),
      findsNothing,
    );
  });

  testWidgets('shows an inline error without hiding loaded values', (
    tester,
  ) async {
    await pumpSummaryCard(
      tester,
      value: summary,
      errorMessage: 'Unable to refresh parking information.',
    );

    expect(find.text('Unable to refresh parking information.'), findsOneWidget);
    expect(find.text('1 pending'), findsOneWidget);
  });

  testWidgets('marks demo data and hides the caption for backend data', (
    tester,
  ) async {
    await pumpSummaryCard(tester, value: summary);
    expect(
      find.text(
        'Requests and guest data are demo until the parking API is connected.',
      ),
      findsOneWidget,
    );

    await pumpSummaryCard(
      tester,
      value: const ParkingSummary(
        assignedSpaces: 1,
        slotRequests: 0,
        pendingSlotRequests: 0,
        guestReservations: 0,
        activeGuestReservations: 0,
        isDemoData: false,
      ),
    );
    expect(
      find.text(
        'Requests and guest data are demo until the parking API is connected.',
      ),
      findsNothing,
    );
  });

  testWidgets('renders at 390x844 in dark theme', (tester) async {
    await pumpSummaryCard(tester, value: summary, theme: AppTheme.dark);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('parking-summary-card')), findsOneWidget);
  });

  testWidgets('renders with a large text scale without overflowing', (
    tester,
  ) async {
    await pumpSummaryCard(tester, value: summary, textScale: 2.0);

    expect(tester.takeException(), isNull);
    expect(find.text('Guest reservations'), findsOneWidget);
  });
}
