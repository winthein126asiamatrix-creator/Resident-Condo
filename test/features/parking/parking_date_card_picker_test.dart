import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/utils/app_dates.dart';
import 'package:test/features/parking/presentation/widgets/parking_date_card_picker.dart';

class _PickerHarness {
  _PickerHarness({DateTime? month, this.selectedDate, this.firstAllowedDate})
    : month = month ?? DateTime(2026, 2);

  DateTime month;
  DateTime? selectedDate;
  DateTime? firstAllowedDate;
  DateTime? lastPicked;

  int previousTaps = 0;
  int nextTaps = 0;
}

Future<_PickerHarness> _pumpPicker(
  WidgetTester tester, {
  DateTime? month,
  DateTime? selectedDate,
  DateTime? firstAllowedDate,
  ThemeData? theme,
  double textScale = 1.0,
}) async {
  final harness = _PickerHarness(
    month: month,
    selectedDate: selectedDate,
    firstAllowedDate: firstAllowedDate,
  );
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
                child: StatefulBuilder(
                  builder: (context, setState) => ParkingDateCardPicker(
                    title: 'Arrival',
                    keyPrefix: 'guest-arrival',
                    selectedDate: harness.selectedDate,
                    visibleMonth: harness.month,
                    firstAllowedDate: harness.firstAllowedDate,
                    onPreviousMonth: () {
                      harness.previousTaps++;
                      setState(
                        () => harness.month = DateTime(
                          harness.month.year,
                          harness.month.month - 1,
                        ),
                      );
                    },
                    onNextMonth: () {
                      harness.nextTaps++;
                      setState(
                        () => harness.month = DateTime(
                          harness.month.year,
                          harness.month.month + 1,
                        ),
                      );
                    },
                    onDateSelected: (date) {
                      harness.lastPicked = date;
                      setState(() => harness.selectedDate = date);
                    },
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
  return harness;
}

int _cardCount(WidgetTester tester) {
  final list = tester.widget<ListView>(find.byType(ListView));
  final delegate = list.childrenDelegate as SliverChildBuilderDelegate;
  return delegate.childCount!;
}

Key _cardKey(DateTime date) => Key(
  'guest-arrival-date-${date.year.toString().padLeft(4, '0')}-'
  '${date.month.toString().padLeft(2, '0')}-'
  '${date.day.toString().padLeft(2, '0')}',
);

void main() {
  testWidgets('generates only the displayed month, handling month lengths', (
    tester,
  ) async {
    await _pumpPicker(tester, month: DateTime(2026, 2));
    expect(_cardCount(tester), 28); // February 2026

    await _pumpPicker(tester, month: DateTime(2027, 4));
    expect(_cardCount(tester), 30); // April

    await _pumpPicker(tester, month: DateTime(2027, 1));
    expect(_cardCount(tester), 31); // January
  });

  testWidgets('handles leap years', (tester) async {
    await _pumpPicker(tester, month: DateTime(2028, 2));
    expect(_cardCount(tester), 29);
  });

  testWidgets('navigates months across a year boundary', (tester) async {
    final harness = await _pumpPicker(tester, month: DateTime(2026, 12));

    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guest-arrival-next-month')));
    await tester.pumpAndSettle();

    expect(harness.nextTaps, 1);
    expect(find.text('January 2027'), findsOneWidget);
    expect(_cardCount(tester), 31);

    await tester.tap(find.byKey(const Key('guest-arrival-prev-month')));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
  });

  testWidgets('navigation is bounded to January 2000 - December 2100', (
    tester,
  ) async {
    IconButton navButton(String key) => tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(IconButton),
      ),
    );

    await _pumpPicker(tester, month: DateTime(2000, 1));
    expect(navButton('guest-arrival-prev-month').onPressed, isNull);
    expect(navButton('guest-arrival-next-month').onPressed, isNotNull);

    await _pumpPicker(tester, month: DateTime(2100, 12));
    expect(navButton('guest-arrival-next-month').onPressed, isNull);
    expect(navButton('guest-arrival-prev-month').onPressed, isNotNull);
  });

  testWidgets('tapping a card selects the date', (tester) async {
    final harness = await _pumpPicker(tester, month: DateTime(2026, 2));

    await tester.tap(find.byKey(_cardKey(DateTime(2026, 2, 4))));
    await tester.pumpAndSettle();

    expect(harness.lastPicked, DateTime(2026, 2, 4));
    expect(harness.selectedDate, DateTime(2026, 2, 4));
  });

  testWidgets('selected card is marked selected, others are not', (
    tester,
  ) async {
    await _pumpPicker(
      tester,
      month: DateTime(2026, 2),
      selectedDate: DateTime(2026, 2, 4),
    );

    final selected = tester.getSemantics(
      find.byKey(_cardKey(DateTime(2026, 2, 4))),
    );
    final other = tester.getSemantics(
      find.byKey(_cardKey(DateTime(2026, 2, 5))),
    );

    expect(selected.flagsCollection.isSelected, Tristate.isTrue);
    expect(other.flagsCollection.isSelected, isNot(Tristate.isTrue));
  });

  testWidgets('dates before the first allowed date are disabled', (
    tester,
  ) async {
    final harness = await _pumpPicker(
      tester,
      month: DateTime(2026, 2),
      firstAllowedDate: DateTime(2026, 2, 3),
    );

    final disabled = tester.getSemantics(
      find.byKey(_cardKey(DateTime(2026, 2, 2))),
    );
    expect(disabled.flagsCollection.isEnabled, Tristate.isFalse);

    await tester.tap(find.byKey(_cardKey(DateTime(2026, 2, 2))));
    await tester.pumpAndSettle();
    expect(harness.lastPicked, isNull);

    await tester.tap(find.byKey(_cardKey(DateTime(2026, 2, 3))));
    await tester.pumpAndSettle();
    expect(harness.lastPicked, DateTime(2026, 2, 3));
  });

  testWidgets('scrolls horizontally to later dates', (tester) async {
    await _pumpPicker(tester, month: DateTime(2026, 1));

    final day31 = find.byKey(_cardKey(DateTime(2026, 1, 31)));
    expect(day31, findsNothing); // lazily built outside the viewport

    await tester.drag(find.byType(ListView), const Offset(-2000, 0));
    await tester.pumpAndSettle();

    expect(day31, findsOneWidget);
  });

  testWidgets('reveals the selected date but never re-scrolls on rebuilds', (
    tester,
  ) async {
    await _pumpPicker(
      tester,
      month: DateTime(2026, 2),
      selectedDate: DateTime(2026, 2, 10),
    );

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    // The selected card was out of view, so it was revealed once.
    expect(scrollable.position.pixels, greaterThan(0));

    // A manual scroll followed by an unrelated rebuild keeps the offset.
    scrollable.position.jumpTo(0);
    await tester.pump();
    await tester.pumpWidget(tester.widget(find.byType(MaterialApp)));
    await tester.pumpAndSettle();

    expect(scrollable.position.pixels, 0);
  });

  testWidgets('renders in dark theme at 390x844', (tester) async {
    await _pumpPicker(tester, month: DateTime(2026, 2), theme: AppTheme.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders with text scale 2.0', (tester) async {
    await _pumpPicker(tester, month: DateTime(2026, 2), textScale: 2.0);
    expect(tester.takeException(), isNull);
  });

  test('weekday abbreviations are locale-aware', () {
    final date = DateTime(2026, 9, 26); // Saturday
    expect(AppDates.weekdayShort(date), 'Sat');
    expect(AppDates.weekdayShort(date, locale: 'en_US'), 'Sat');
    expect(AppDates.weekdayShort(date, locale: 'zh'), '周六');
    expect(AppDates.weekdayShort(date, locale: 'my'), isNot('Sat'));
    expect(AppDates.weekdayShort(date, locale: 'my').isNotEmpty, isTrue);
    // Unknown locales fall back to English instead of throwing.
    expect(AppDates.weekdayShort(date, locale: 'xx'), 'Sat');
  });
}
