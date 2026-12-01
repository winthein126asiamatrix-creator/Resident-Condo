import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';

ServiceTimeSlot slot({
  int id = 1,
  String start = '09:00',
  String end = '11:00',
  String status = 'available',
  String date = '2026-12-01',
  String timezone = 'UTC',
}) {
  return ServiceTimeSlot(
    id: id,
    startTime: start,
    endTime: end,
    status: status,
    sourceDate: date,
    sourceStartTime: start,
    sourceEndTime: end,
    // Mirror ServiceTimeSlot.fromJson: device-local display times are provided.
    displayStartTime: _local12(start),
    displayEndTime: _local12(end),
    timezone: timezone,
  );
}

String _local12(String hhmm) {
  final parts = hhmm.split(':');
  var hour = int.parse(parts[0]);
  final minute = int.parse(parts[1]);
  final period = hour >= 12 ? 'PM' : 'AM';
  hour = hour % 12 == 0 ? 12 : hour % 12;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
}

CondoService service(List<ServiceAvailableDate> availableDates) {
  return CondoService(
    id: 1,
    category: ServiceCategory.other,
    name: 'Deep clean',
    availableDates: availableDates,
  );
}

ServiceAvailableDate avail(
  String date, {
  List<ServiceTimeSlot> slots = const <ServiceTimeSlot>[],
  String? sourceDate,
}) {
  return ServiceAvailableDate(
    date: date,
    sourceDate: sourceDate ?? date,
    slots: slots,
  );
}

void main() {
  // Today's reference date in tests; December 2026, Tuesday Dec 1 2026.
  final today = DateTime(2026, 12, 1);

  group('ServiceTimePeriod grouping (actual slot time, not index)', () {
    test('morning < 12:00, afternoon 12:00-16:59, evening >= 17:00', () {
      expect(
        ServiceScheduling.periodForSlot(slot(start: '08:00')),
        ServiceTimePeriod.morning,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '11:59')),
        ServiceTimePeriod.morning,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '12:00')),
        ServiceTimePeriod.afternoon,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '14:30')),
        ServiceTimePeriod.afternoon,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '16:59')),
        ServiceTimePeriod.afternoon,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '17:00')),
        ServiceTimePeriod.evening,
      );
      expect(
        ServiceScheduling.periodForSlot(slot(start: '19:30')),
        ServiceTimePeriod.evening,
      );
    });

    test('grouping reads actual slot time, not list order', () {
      final slots = <ServiceTimeSlot>[
        slot(id: 1, start: '18:00'), // evening first in list
        slot(id: 2, start: '08:00'), // morning second
        slot(id: 3, start: '13:00'), // afternoon third
      ];
      expect(
        ServiceScheduling.slotsForPeriod(
          slots,
          ServiceTimePeriod.morning,
        ).map((s) => s.id),
        <int>[2],
      );
      expect(
        ServiceScheduling.slotsForPeriod(
          slots,
          ServiceTimePeriod.afternoon,
        ).map((s) => s.id),
        <int>[3],
      );
      expect(
        ServiceScheduling.slotsForPeriod(
          slots,
          ServiceTimePeriod.evening,
        ).map((s) => s.id),
        <int>[1],
      );
      // results are sorted by time
      expect(
        ServiceScheduling.slotsForPeriod(
          slots,
          ServiceTimePeriod.morning,
        ).first.id,
        2,
      );
    });

    test('available counts per period exclude booked slots', () {
      final slots = <ServiceTimeSlot>[
        slot(id: 1, start: '09:00'),
        slot(id: 2, start: '10:00', status: 'booked'),
        slot(id: 3, start: '13:00'),
        slot(id: 4, start: '14:00', status: 'booked'),
        slot(id: 5, start: '18:00'),
      ];
      expect(
        ServiceScheduling.availableCountForPeriod(
          slots,
          ServiceTimePeriod.morning,
        ),
        1,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          slots,
          ServiceTimePeriod.afternoon,
        ),
        1,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          slots,
          ServiceTimePeriod.evening,
        ),
        1,
      );
      expect(ServiceScheduling.availableSlotCount(slots), 3);
    });

    test('three ordered periods', () {
      expect(ServiceTimePeriod.ordered, <ServiceTimePeriod>[
        ServiceTimePeriod.morning,
        ServiceTimePeriod.afternoon,
        ServiceTimePeriod.evening,
      ]);
      expect(ServiceTimePeriod.morning.label, 'Morning');
      expect(ServiceTimePeriod.afternoon.label, 'Afternoon');
      expect(ServiceTimePeriod.evening.label, 'Evening');
    });
  });

  group('Available / booked slot states', () {
    test('isAvailable only for status available', () {
      expect(slot(status: 'available').isAvailable, isTrue);
      expect(slot(status: 'booked').isAvailable, isFalse);
      expect(slot(status: 'unavailable').isAvailable, isFalse);
      expect(slot(status: '').isAvailable, isFalse);
    });

    test('slotIsBooked is inverse of available', () {
      expect(
        ServiceScheduling.slotIsBooked(slot(status: 'available')),
        isFalse,
      );
      expect(ServiceScheduling.slotIsBooked(slot(status: 'booked')), isTrue);
    });

    test('booked slots are retained unless hideBooked filters display', () {
      final slots = <ServiceTimeSlot>[
        slot(id: 1, start: '09:00'),
        slot(id: 2, start: '10:00', status: 'booked'),
      ];
      expect(
        ServiceScheduling.slotsForPeriod(
          slots,
          ServiceTimePeriod.morning,
        ).length,
        2,
      );
      final hidden = ServiceScheduling.slotsForPeriod(
        slots,
        ServiceTimePeriod.morning,
        hideBooked: true,
      );
      expect(hidden.length, 1);
      expect(hidden.single.id, 1);
      // underlying list untouched
      expect(slots.length, 2);
      expect(slots.any((s) => !s.isAvailable), isTrue);
    });

    test('booked slot cannot be selected / still-available check', () {
      final svc = service(<ServiceAvailableDate>[
        avail('2026-12-02', slots: <ServiceTimeSlot>[slot(id: 5)]),
      ]);
      final day = DateTime(2026, 12, 2);
      expect(ServiceScheduling.isSlotStillAvailable(svc, day, 5), isTrue);
      expect(ServiceScheduling.isSlotStillAvailable(svc, day, 999), isFalse);
      expect(ServiceScheduling.isSlotStillAvailable(svc, day, null), isFalse);
    });
  });

  group('12-hour AM/PM formatting', () {
    test('consistent 12-hour format', () {
      expect(ServiceScheduling.formatMinutes12(0), '12:00 AM');
      expect(ServiceScheduling.formatMinutes12(9 * 60), '9:00 AM');
      expect(ServiceScheduling.formatMinutes12(12 * 60), '12:00 PM');
      expect(ServiceScheduling.formatMinutes12(13 * 60 + 5), '1:05 PM');
      expect(ServiceScheduling.formatMinutes12(23 * 60 + 59), '11:59 PM');
    });

    test('slot label is start - end 12-hour', () {
      final s = slot(start: '09:00', end: '11:00');
      expect(ServiceScheduling.slotLabel(s), '9:00 AM – 11:00 AM');
      expect(ServiceScheduling.slotStartLabel(s), '9:00 AM');
      expect(ServiceScheduling.slotEndLabel(s), '11:00 AM');
    });

    test('parseMinutesOfDay handles 24h and 12h', () {
      expect(ServiceScheduling.parseMinutesOfDay('09:00'), 540);
      expect(ServiceScheduling.parseMinutesOfDay('9:30'), 570);
      expect(ServiceScheduling.parseMinutesOfDay('2:15 PM'), 14 * 60 + 15);
      expect(ServiceScheduling.parseMinutesOfDay('12:00 AM'), 0);
      expect(ServiceScheduling.parseMinutesOfDay('nope'), isNull);
    });

    test('bookingSlotValue keeps original API times for payload', () {
      final s = slot(start: '14:00', end: '15:30');
      expect(ServiceScheduling.bookingSlotValue(s), '14:00 - 15:30');
    });
  });

  group('Monday-first monthly calendar layout', () {
    test('weekday labels Monday first', () {
      expect(ServiceScheduling.weekdayLabels, <String>[
        'Mo',
        'Tu',
        'We',
        'Th',
        'Fr',
        'Sa',
        'Su',
      ]);
    });

    test('leading blanks put first day on correct weekday, Monday-first', () {
      // Dec 1 2026 is a Tuesday -> 1 leading blank.
      expect(ServiceScheduling.leadingBlanks(DateTime(2026, 12, 1)), 1);
      // A month starting Monday -> 0 leading.
      expect(ServiceScheduling.leadingBlanks(DateTime(2026, 2, 1)), 6);
      // 2024-09-01 is a Sunday -> 6 leading.
      expect(ServiceScheduling.leadingBlanks(DateTime(2024, 9, 1)), 6);
      // 2026-11-01 is a Sunday -> 6 leading.
      expect(ServiceScheduling.leadingBlanks(DateTime(2026, 11, 1)), 6);
    });

    test('days in month, incl leap years', () {
      expect(ServiceScheduling.daysInMonth(2026, 12), 31);
      expect(ServiceScheduling.daysInMonth(2026, 2), 28);
      expect(ServiceScheduling.daysInMonth(2024, 2), 29); // leap
      expect(ServiceScheduling.daysInMonth(2026, 4), 30);
      expect(ServiceScheduling.daysInMonth(2026, 11), 30);
      expect(ServiceScheduling.daysInMonth(2100, 2), 28); // not leap
    });

    test('buildMonthCalendar emits full weeks and correct grid', () {
      final svc = service(const <ServiceAvailableDate>[]);
      final cells = ServiceScheduling.buildMonthCalendar(
        svc,
        DateTime(2026, 12, 1),
        now: today,
      );
      expect(cells.length % 7, 0);
      expect(cells.length, greaterThanOrEqualTo(28));
      // leading pad cell from Nov
      expect(cells.first.inCurrentMonth, isFalse);
      expect(cells.first.date, DateTime(2026, 11, 30));
      // first in-month cell is Dec 1 Tuesday
      final firstInMonth = cells.firstWhere((c) => c.inCurrentMonth);
      expect(firstInMonth.date, DateTime(2026, 12, 1));
      expect(firstInMonth.date.weekday, DateTime.tuesday);
      // position in grid: index 1 (after one leading blank)
      expect(cells.indexWhere((c) => c.inCurrentMonth), 1);
      // last in-month day
      final inMonth = cells.where((c) => c.inCurrentMonth).toList();
      expect(inMonth.length, 31);
      expect(inMonth.last.date, DateTime(2026, 12, 31));
    });

    test('Monday-first: a Sunday lands in last column', () {
      final svc = service(const <ServiceAvailableDate>[]);
      final cells = ServiceScheduling.buildMonthCalendar(
        svc,
        DateTime(2026, 12, 1),
        now: today,
      );
      final dec6 = cells.firstWhere((c) => c.date == DateTime(2026, 12, 6));
      // column index within its week == 6 (Sunday, last column)
      final idx = cells.indexOf(dec6);
      expect(idx % 7, 6);
      expect(dec6.date.weekday, DateTime.sunday);
    });
  });

  group('Past-date restriction', () {
    final svc = service(<ServiceAvailableDate>[
      avail('2026-11-30', slots: <ServiceTimeSlot>[slot(date: '2026-11-30')]),
      avail('2026-12-01', slots: <ServiceTimeSlot>[slot(date: '2026-12-01')]),
      avail('2026-12-02', slots: <ServiceTimeSlot>[slot(date: '2026-12-02')]),
    ]);

    test('isPast', () {
      expect(ServiceScheduling.isPast(DateTime(2026, 11, 30), today), isTrue);
      expect(ServiceScheduling.isPast(DateTime(2026, 12, 1), today), isFalse);
      expect(ServiceScheduling.isPast(DateTime(2026, 12, 2), today), isFalse);
    });

    test('past dates are not selectable', () {
      expect(
        ServiceScheduling.isDateSelectable(
          svc,
          DateTime(2026, 11, 30),
          now: today,
        ),
        isFalse,
      );
      expect(
        ServiceScheduling.isDateSelectable(
          svc,
          DateTime(2026, 12, 1),
          now: today,
        ),
        isTrue,
      );
    });

    test('firstSelectableDate never returns a past date', () {
      final first = ServiceScheduling.firstSelectableDate(svc, now: today);
      expect(first, DateTime(2026, 12, 1));
    });
  });

  group('Closed on Sundays', () {
    test('Sunday with no available slots + evidence => closedOnSundays', () {
      final svc = service(<ServiceAvailableDate>[
        avail('2026-12-05', slots: <ServiceTimeSlot>[slot(date: '2026-12-05')]),
        avail('2026-12-06', slots: const <ServiceTimeSlot>[]), // Sunday closed
        avail('2026-12-07', slots: <ServiceTimeSlot>[slot(date: '2026-12-07')]),
      ]);
      expect(ServiceScheduling.closedOnSundays(svc), isTrue);
      // Sunday not selectable
      expect(
        ServiceScheduling.isDateSelectable(
          svc,
          DateTime(2026, 12, 6),
          now: today,
          closedOnSundays: true,
        ),
        isFalse,
      );
    });

    test('not closed on Sundays when a Sunday has available slots', () {
      final svc = service(<ServiceAvailableDate>[
        avail('2026-12-06', slots: <ServiceTimeSlot>[slot(date: '2026-12-06')]),
      ]);
      expect(ServiceScheduling.closedOnSundays(svc), isFalse);
    });

    test('not closed on Sundays without any availability data', () {
      expect(
        ServiceScheduling.closedOnSundays(
          service(const <ServiceAvailableDate>[]),
        ),
        isFalse,
      );
    });
  });

  group('Available / unavailable date indicators', () {
    test('green dot only when real available slots exist', () {
      final svc = service(<ServiceAvailableDate>[
        avail('2026-12-02', slots: <ServiceTimeSlot>[slot(date: '2026-12-02')]),
        avail('2026-12-03', slots: const <ServiceTimeSlot>[]), // no slots
        avail(
          '2026-12-04',
          slots: <ServiceTimeSlot>[slot(status: 'booked', date: '2026-12-04')],
        ), // only booked
      ]);
      expect(
        ServiceScheduling.hasAvailableSlots(svc, DateTime(2026, 12, 2)),
        isTrue,
      );
      expect(
        ServiceScheduling.hasAvailableSlots(svc, DateTime(2026, 12, 3)),
        isFalse,
      );
      expect(
        ServiceScheduling.hasAvailableSlots(svc, DateTime(2026, 12, 4)),
        isFalse,
      );
      expect(
        ServiceScheduling.hasAvailableSlots(svc, DateTime(2026, 12, 9)),
        isFalse,
      );
    });

    test('calendar day cells expose hasAvailableSlots + selectability', () {
      final svc = service(<ServiceAvailableDate>[
        avail('2026-12-02', slots: <ServiceTimeSlot>[slot(date: '2026-12-02')]),
      ]);
      final cells = ServiceScheduling.buildMonthCalendar(
        svc,
        DateTime(2026, 12, 1),
        now: today,
      );
      final dec2 = cells.firstWhere((c) => c.date == DateTime(2026, 12, 2));
      final dec3 = cells.firstWhere((c) => c.date == DateTime(2026, 12, 3));
      expect(dec2.hasAvailableSlots, isTrue);
      expect(dec2.isSelectable, isTrue);
      expect(dec3.hasAvailableSlots, isFalse);
      expect(dec3.isSelectable, isFalse); // disabled/unavailable
    });
  });

  group('Calendar month navigation data', () {
    test('addMonths + firstOfMonth', () {
      expect(
        ServiceScheduling.addMonths(DateTime(2026, 12, 15), -1),
        DateTime(2026, 11, 15),
      );
      expect(
        ServiceScheduling.addMonths(DateTime(2026, 12, 15), 1),
        DateTime(2027, 1, 15),
      );
      expect(
        ServiceScheduling.firstOfMonth(DateTime(2026, 12, 15)),
        DateTime(2026, 12, 1),
      );
      // month end clamp
      expect(
        ServiceScheduling.addMonths(DateTime(2026, 1, 31), 1),
        DateTime(2026, 2, 28),
      );
    });

    test('formatMonthYear', () {
      expect(
        ServiceScheduling.formatMonthYear(DateTime(2026, 12, 1)),
        'December 2026',
      );
    });
  });
}
