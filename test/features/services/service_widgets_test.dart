import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/theme/app_palette.dart';
import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/presentation/widgets/service_date_picker.dart';
import 'package:test/features/services/presentation/widgets/service_selected_visit_bar.dart';
import 'package:test/features/services/presentation/widgets/service_time_slot_section.dart';

String _local12(String hhmm) {
  final parts = hhmm.split(':');
  var hour = int.parse(parts[0]);
  final minute = int.parse(parts[1]);
  final period = hour >= 12 ? 'PM' : 'AM';
  hour = hour % 12 == 0 ? 12 : hour % 12;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
}

Widget wrap(Widget child) => ScreenUtilInit(
  designSize: const Size(390, 844),
  builder: (context, _) => MaterialApp(home: Scaffold(body: child)),
);

void main() {
  group('ServiceSelectedVisitBar', () {
    testWidgets('Pick a time + disabled Confirm when nothing selected', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          ServiceSelectedVisitBar(
            selectedVisitLabel: null,
            canConfirm: false,
            isSubmitting: false,
            onConfirm: () => tapped++,
          ),
        ),
      );
      expect(find.text('Selected visit'), findsOneWidget);
      expect(find.text('Pick a time'), findsOneWidget);

      final button = tester.widget<FilledButton>(
        find.byKey(const Key('confirm-service-booking')),
      );
      expect(button.onPressed, isNull); // disabled

      await tester.tap(find.byKey(const Key('confirm-service-booking')));
      expect(tapped, 0);
    });

    testWidgets('enabled Confirm once valid; shows visit label', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          ServiceSelectedVisitBar(
            selectedVisitLabel: 'Dec 1, 2026 · 9:00 AM – 11:00 AM',
            canConfirm: true,
            isSubmitting: false,
            onConfirm: () => tapped++,
          ),
        ),
      );
      expect(find.text('Dec 1, 2026 · 9:00 AM – 11:00 AM'), findsOneWidget);
      expect(find.text('Pick a time'), findsNothing);
      await tester.tap(find.byKey(const Key('confirm-service-booking')));
      expect(tapped, 1);
    });

    testWidgets('loading state blocks taps + shows spinner', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          ServiceSelectedVisitBar(
            selectedVisitLabel: 'x',
            canConfirm: true,
            isSubmitting: true,
            onConfirm: () => tapped++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm-service-booking')));
      expect(tapped, 0); // no duplicate submission
    });
  });

  group('ServiceDatePicker', () {
    ServiceTimeSlot s(String date) => ServiceTimeSlot(
      id: 1,
      startTime: '09:00',
      endTime: '11:00',
      status: 'available',
      sourceDate: date,
      sourceStartTime: '09:00',
      sourceEndTime: '11:00',
    );

    testWidgets('renders header, month, weekdays Monday-first', (tester) async {
      final service = CondoService(
        id: 1,
        name: 'x',
        availableDates: <ServiceAvailableDate>[
          ServiceAvailableDate(
            date: '2999-12-02',
            slots: <ServiceTimeSlot>[s('2999-12-02')],
          ),
        ],
      );
      await tester.pumpWidget(
        wrap(
          ServiceDatePicker(
            service: service,
            selectedDate: DateTime(2999, 12, 2),
            visibleMonth: DateTime(2999, 12, 1),
            onPreviousMonth: () {},
            onNextMonth: () {},
            onDateSelected: (_) {},
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('December 2999'), findsOneWidget);
      for (final w in ServiceScheduling.weekdayLabels) {
        expect(find.text(w), findsOneWidget);
      }
      expect(
        find.byKey(const Key('service-calendar-prev-month')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('service-calendar-next-month')),
        findsOneWidget,
      );
    });

    testWidgets('month navigation invokes callbacks', (tester) async {
      var prev = 0, next = 0;
      final service = CondoService(id: 1, name: 'x');
      await tester.pumpWidget(
        wrap(
          ServiceDatePicker(
            service: service,
            selectedDate: null,
            visibleMonth: DateTime(2999, 12, 1),
            onPreviousMonth: () => prev++,
            onNextMonth: () => next++,
            onDateSelected: (_) {},
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('service-calendar-prev-month')));
      await tester.tap(find.byKey(const Key('service-calendar-next-month')));
      expect(prev, 1);
      expect(next, 1);
    });
  });

  group('ServiceTimeSlotSection', () {
    ServiceTimeSlot s(int id, String start, {String status = 'available'}) =>
        ServiceTimeSlot(
          id: id,
          startTime: start,
          endTime: '11:00',
          status: status,
          sourceDate: '2999-12-02',
          sourceStartTime: start,
          sourceEndTime: '11:00',
          displayStartTime: _local12(start),
          displayEndTime: '11:00 AM',
        );

    testWidgets('two period tabs + 12h slots', (tester) async {
      await tester.pumpWidget(
        wrap(
          ServiceTimeSlotSection(
            isLoading: false,
            error: null,
            selectedDateLabel: 'Dec 2, 2999',
            allSlots: <ServiceTimeSlot>[
              s(1, '09:00'),
              s(2, '10:00', status: 'booked'),
              s(3, '13:00'),
              s(4, '18:00'),
            ],
            period: ServiceTimePeriod.morning,
            selectedSlotId: null,
            onPeriodChanged: (_) {},
            onSlotSelected: (_) {},
            onRetry: () {},
          ),
        ),
      );
      expect(find.text('Time slot'), findsOneWidget);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Afternoon'), findsOneWidget);
      expect(find.text('Evening'), findsNothing);
      expect(find.text('9:00 AM'), findsOneWidget); // 12h, start only
      expect(find.text('Hide booked times'), findsNothing);
      expect(find.textContaining('available'), findsOneWidget);
    });

    testWidgets('loading + empty + error states', (tester) async {
      Widget section({
        bool isLoading = false,
        String? error,
        List<ServiceTimeSlot> slots = const <ServiceTimeSlot>[],
      }) => wrap(
        ServiceTimeSlotSection(
          isLoading: isLoading,
          error: error,
          selectedDateLabel: 'Dec 2, 2999',
          allSlots: slots,
          period: ServiceTimePeriod.morning,
          selectedSlotId: null,
          onPeriodChanged: (_) {},
          onSlotSelected: (_) {},
          onRetry: () {},
        ),
      );

      await tester.pumpWidget(section(isLoading: true));
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      await tester.pumpWidget(section());
      expect(find.text('No times in this period'), findsOneWidget);

      await tester.pumpWidget(section(error: 'nope'));
      expect(find.text('Couldn\'t load times'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('HorizontalDateCardPicker (Variant B)', () {
    CondoService svc(List<ServiceAvailableDate> dates) =>
        CondoService(id: 1, name: 'x', availableDates: dates);

    testWidgets('horizontal cards, weekday + number + month, month nav', (
      tester,
    ) async {
      var prev = 0, next = 0;
      await tester.pumpWidget(
        wrap(
          HorizontalDateCardPicker(
            service: svc(<ServiceAvailableDate>[
              ServiceAvailableDate(
                date: '2999-12-02',
                slots: <ServiceTimeSlot>[
                  ServiceTimeSlot(
                    id: 1,
                    startTime: '09:00',
                    endTime: '11:00',
                    status: 'available',
                    sourceDate: '2999-12-02',
                    sourceStartTime: '09:00',
                    sourceEndTime: '11:00',
                  ),
                ],
              ),
            ]),
            selectedDate: DateTime(2999, 12, 2),
            visibleMonth: DateTime(2999, 12, 1),
            onPreviousMonth: () => prev++,
            onNextMonth: () => next++,
            onDateSelected: (_) {},
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      expect(find.text('December 2999'), findsOneWidget);
      expect(find.text('WED'), findsWidgets); // weekday
      expect(find.text('Dec'), findsWidgets); // abbreviated month
      expect(find.text('2'), findsWidgets); // prominent number
      expect(
        find.byKey(const Key('service-horizontal-prev-month')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('service-horizontal-next-month')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('service-horizontal-prev-month')));
      await tester.tap(find.byKey(const Key('service-horizontal-next-month')));
      expect(prev, 1);
      expect(next, 1);
    });

    testWidgets('selecting available date uses same onDateSelected callback', (
      tester,
    ) async {
      DateTime? picked;
      await tester.pumpWidget(
        wrap(
          HorizontalDateCardPicker(
            service: svc(<ServiceAvailableDate>[
              ServiceAvailableDate(
                date: '2999-12-02',
                slots: <ServiceTimeSlot>[
                  ServiceTimeSlot(
                    id: 1,
                    startTime: '09:00',
                    endTime: '11:00',
                    status: 'available',
                    sourceDate: '2999-12-02',
                    sourceStartTime: '09:00',
                    sourceEndTime: '11:00',
                  ),
                ],
              ),
            ]),
            selectedDate: null,
            visibleMonth: DateTime(2999, 12, 1),
            onPreviousMonth: () {},
            onNextMonth: () {},
            onDateSelected: (d) => picked = d,
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const Key('service-horizontal-day-2999-12-02')),
      );
      expect(picked, DateTime(2999, 12, 2));
    });

    testWidgets('unavailable Sunday remains selectable', (tester) async {
      DateTime? picked;
      // 2999-12-06 is a Sunday; no slots does not disable the date.
      await tester.pumpWidget(
        wrap(
          HorizontalDateCardPicker(
            service: svc(<ServiceAvailableDate>[
              ServiceAvailableDate(
                date: '2999-12-02',
                slots: <ServiceTimeSlot>[
                  ServiceTimeSlot(
                    id: 1,
                    startTime: '09:00',
                    endTime: '11:00',
                    status: 'available',
                    sourceDate: '2999-12-02',
                    sourceStartTime: '09:00',
                    sourceEndTime: '11:00',
                  ),
                ],
              ),
              ServiceAvailableDate(
                date: '2999-12-06',
                slots: const <ServiceTimeSlot>[],
              ),
            ]),
            selectedDate: null,
            visibleMonth: DateTime(2999, 12, 1),
            unavailablePeriods: <UnavailablePeriod>[
              UnavailablePeriod(
                start: DateTime.utc(2999, 12, 5, 20),
                end: DateTime.utc(2999, 12, 6, 20),
              ),
            ],
            timezone: 'UTC',
            onPreviousMonth: () {},
            onNextMonth: () {},
            onDateSelected: (d) => picked = d,
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      final cardKey = const Key('service-horizontal-day-2999-12-06');
      final inkWell = tester.widget<InkWell>(
        find.descendant(
          of: find.byKey(cardKey),
          matching: find.byType(InkWell),
        ),
      );
      expect(inkWell.onTap, isNotNull);
      final labels = tester.widgetList<Text>(
        find.descendant(of: find.byKey(cardKey), matching: find.byType(Text)),
      );
      expect(
        labels.any((text) => text.style?.color == AppPalette.danger),
        isTrue,
      );
      await tester.tap(find.byKey(cardKey));
      expect(picked, DateTime(2999, 12, 6));
      // past day not present in current month grid navigation; ensure no crash
      expect(tester.takeException(), isNull);
    });
  });
  testWidgets('_DateCard _DateChip layout, no overflow, any width', (
    tester,
  ) async {
    CondoService svc() => CondoService(
      id: 1,
      name: 'x',
      availableDates: <ServiceAvailableDate>[
        ServiceAvailableDate(
          date: '2999-12-02',
          slots: <ServiceTimeSlot>[
            ServiceTimeSlot(
              id: 1,
              startTime: '09:00',
              endTime: '11:00',
              status: 'available',
              sourceDate: '2999-12-02',
              sourceStartTime: '09:00',
              sourceEndTime: '11:00',
            ),
          ],
        ),
      ],
    );

    for (final size in <Size>[
      const Size(320, 640),
      const Size(390, 844),
      const Size(800, 600),
      const Size(1024, 768),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        wrap(
          HorizontalDateCardPicker(
            service: svc(),
            selectedDate: DateTime(2999, 12, 2),
            visibleMonth: DateTime(2999, 12, 1),
            onPreviousMonth: () {},
            onNextMonth: () {},
            onDateSelected: (_) {},
            today: DateTime(2999, 12, 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final rendered = tester.getSize(
        find.byKey(const Key('service-horizontal-day-2999-12-02')),
      );
      expect(rendered.height, greaterThan(0)); // natural height, no forced 50
      expect(rendered.width, closeTo(62, 1)); // width 62, preserved
      expect(tester.takeException(), isNull); // no RenderFlex overflow
    }
    tester.view.reset();
  });
}
