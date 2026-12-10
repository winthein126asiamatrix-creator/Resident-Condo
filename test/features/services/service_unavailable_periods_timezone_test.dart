import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:test/core/cache/api_cache_store.dart';
import 'package:test/core/cache/app_cache_database.dart';
import 'package:test/core/network/api_end_points.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/features/services/data/datasources/condo_service_local_data_source.dart';
import 'package:test/features/services/data/datasources/condo_service_remote_data_source.dart';
import 'package:test/features/services/data/repositories/condo_service_repository_impl.dart';
import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/repositories/condo_service_repository.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/domain/usecases/condo_service_usecases.dart';
import 'package:test/features/services/presentation/controllers/condo_service_controller.dart';
import 'package:test/features/services/presentation/widgets/service_date_picker.dart';
import 'package:test/features/services/presentation/widgets/service_time_slot_section.dart';

const kServiceId = 'rbt_4';
const kServiceTimezone = 'Asia/Yangon';

/// Well before every fixture date, so the independent `past` filter never fires.
final kNow = DateTime.utc(2026, 12, 1);

const kRenderedSlots = <String>[
  '08:00 AM',
  '09:00 AM',
  '10:00 AM',
  '11:00 AM',
  '12:00 PM',
  '01:00 PM',
  '02:00 PM',
  '03:00 PM',
  '04:00 PM',
];

/// Rendered slot text (start – end) for the default 60-minute fixture.
const kRenderedSlotRanges = <String>[
  '08:00 AM – 09:00 AM',
  '09:00 AM – 10:00 AM',
  '10:00 AM – 11:00 AM',
  '11:00 AM – 12:00 PM',
  '12:00 PM – 01:00 PM',
  '01:00 PM – 02:00 PM',
  '02:00 PM – 03:00 PM',
  '03:00 PM – 04:00 PM',
  '04:00 PM – 05:00 PM',
];

/// Expected blocked slot ids for the exact `rbt_4` response below.
const kExpectedBlocked = <String, List<int>>{
  '2026-12-07': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-08': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-09': <int>[0, 1, 2, 4],
  '2026-12-10': <int>[0, 4, 8],
  '2026-12-11': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-12': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-13': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-14': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-15': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-16': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-17': <int>[4],
  '2026-12-18': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-19': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
  '2026-12-20': <int>[0, 1, 2, 3, 4, 5, 6, 7, 8],
};

Map<String, dynamic> _period(
  String start,
  String end, [
  String code = 'OUTSIDE_WORKING_HOURS',
]) => <String, dynamic>{
  'start': start,
  'end': end,
  'code': code,
  'reason': code == 'OUTSIDE_WORKING_HOURS'
      ? 'Outside working hours.'
      : 'Existing booking conflict.',
};

/// Exact `GET /api/v1/services/rbt_4/unavailable-periods` response.
final Map<String, dynamic> kRbt4Response = <String, dynamic>{
  'service_id': kServiceId,
  'timezone': 'UTC',
  'unavailable_periods': <dynamic>[
    _period('2026-12-07T01:30:00+00:00', '2026-12-07T10:30:00+00:00'),
    _period('2026-12-08T01:30:00+00:00', '2026-12-08T10:30:00+00:00'),
    _period('2026-12-09T01:30:00+00:00', '2026-12-09T04:00:00+00:00'),
    _period('2026-12-09T05:30:00+00:00', '2026-12-09T06:30:00+00:00'),
    _period(
      '2026-12-10T01:30:00+00:00',
      '2026-12-10T02:30:00+00:00',
      'EXISTING_BOOKING_CONFLICT',
    ),
    _period('2026-12-10T05:30:00+00:00', '2026-12-10T06:30:00+00:00'),
    _period(
      '2026-12-10T09:30:00+00:00',
      '2026-12-10T10:30:00+00:00',
      'EXISTING_BOOKING_CONFLICT',
    ),
    _period('2026-12-11T01:30:00+00:00', '2026-12-11T10:30:00+00:00'),
    _period('2026-12-12T01:30:00+00:00', '2026-12-12T10:30:00+00:00'),
    _period('2026-12-13T01:30:00+00:00', '2026-12-13T10:30:00+00:00'),
    _period('2026-12-14T01:30:00+00:00', '2026-12-14T10:30:00+00:00'),
    _period('2026-12-15T01:30:00+00:00', '2026-12-15T10:30:00+00:00'),
    _period('2026-12-16T01:30:00+00:00', '2026-12-16T10:30:00+00:00'),
    _period('2026-12-17T05:30:00+00:00', '2026-12-17T06:30:00+00:00'),
    _period('2026-12-18T01:30:00+00:00', '2026-12-18T10:30:00+00:00'),
    _period('2026-12-19T01:30:00+00:00', '2026-12-19T10:30:00+00:00'),
    _period('2026-12-20T01:30:00+00:00', '2026-12-20T10:30:00+00:00'),
  ],
};

ServiceUnavailablePeriods get kPeriods =>
    ServiceUnavailablePeriods.fromJson(kRbt4Response);

CondoService serviceWithSettings({
  String id = kServiceId,
  String timezone = kServiceTimezone,
  int? durationMinutes,
  String? startTime,
  String? endTime,
}) => CondoService(
  id: id,
  name: 'Deep clean',
  timezone: timezone,
  bookingTimeSettings:
      durationMinutes == null && startTime == null && endTime == null
      ? null
      : ServiceBookingTimeSettings(
          durationMinutes: durationMinutes,
          availabilityStartTime: startTime,
          availabilityEndTime: endTime,
        ),
);

/// rbt_4: 60-minute bookings, 08:00-17:00 working hours.
CondoService serviceIn(String timezone) => serviceWithSettings(
  timezone: timezone,
  durationMinutes: 60,
  startTime: '08:00',
  endTime: '17:00',
);

List<ServiceTimeSlot> slotsForService(
  CondoService service,
  DateTime day, {
  List<UnavailablePeriod>? periods,
  String? timezone,
  DateTime? now,
}) => ServiceScheduling.slotsForDate(
  service,
  day,
  unavailablePeriods: periods ?? kPeriods.periods,
  timezone: timezone ?? service.timezone,
  now: now ?? kNow,
);

List<ServiceTimeSlot> slotsFor(
  DateTime day, {
  String timezone = kServiceTimezone,
  List<UnavailablePeriod>? periods,
  DateTime? now,
}) => slotsForService(
  serviceIn(timezone),
  day,
  periods: periods,
  timezone: timezone,
  now: now,
);

List<int> blockedIds(List<ServiceTimeSlot> slots) => slots
    .where((slot) => !slot.isAvailable)
    .map((slot) => slot.id)
    .toList(growable: false);

List<int> availableIds(List<ServiceTimeSlot> slots) => slots
    .where((slot) => slot.isAvailable)
    .map((slot) => slot.id)
    .toList(growable: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('unavailable-period response contract', () {
    test('service_id stays the exact API string through serialization', () {
      final periods = kPeriods;
      expect(periods.serviceId, kServiceId);
      expect(periods.timezone, 'UTC');
      expect(periods.periods.length, 17);

      expect(periods.toJson()['service_id'], kServiceId);

      final restored = ServiceUnavailablePeriods.fromJson(
        jsonDecode(jsonEncode(periods.toJson())),
      );
      expect(restored.serviceId, kServiceId);
      expect(restored.timezone, 'UTC');
      expect(restored.periods.length, periods.periods.length);

      // A non-numeric id must not be lost to an integer parse.
      final numeric = jsonDecode(
        jsonEncode(<String, dynamic>{
          'service_id': '42',
          'timezone': 'UTC',
          'unavailable_periods': <dynamic>[],
        }),
      );
      expect(ServiceUnavailablePeriods.fromJson(numeric).serviceId, '42');
    });

    test('missing, blank, or non-string service_id is rejected', () {
      Map<String, dynamic> response(Object? serviceId) => <String, dynamic>{
        'service_id': ?serviceId,
        'timezone': 'UTC',
        'unavailable_periods': <dynamic>[],
      };

      expect(
        () => ServiceUnavailablePeriods.fromJson(response(null)),
        throwsFormatException,
      );
      expect(
        () => ServiceUnavailablePeriods.fromJson(response('')),
        throwsFormatException,
      );
      expect(
        () => ServiceUnavailablePeriods.fromJson(response('   ')),
        throwsFormatException,
      );
      expect(
        () => ServiceUnavailablePeriods.fromJson(response(1)),
        throwsFormatException,
      );
    });

    test('start/end are preserved as absolute UTC instants', () {
      for (final period in kPeriods.periods) {
        expect(period.start.isUtc, isTrue);
        expect(period.end.isUtc, isTrue);
        expect(period.start.timeZoneOffset, Duration.zero);
        expect(period.end.timeZoneOffset, Duration.zero);
      }

      final offset = UnavailablePeriod.fromJson(
        _period('2026-12-09T01:30:00+00:00', '2026-12-09T02:30:00+00:00'),
      );
      final zulu = UnavailablePeriod.fromJson(
        _period('2026-12-09T01:30:00Z', '2026-12-09T02:30:00Z'),
      );
      expect(offset.start, DateTime.utc(2026, 12, 9, 1, 30));
      expect(offset.end, DateTime.utc(2026, 12, 9, 2, 30));
      expect(zulu.start, offset.start);
      expect(zulu.end, offset.end);
      expect(offset.toJson()['start'], endsWith('Z'));
      expect(offset.toJson()['end'], endsWith('Z'));

      // A timestamp without an offset must never be read as device local time.
      expect(
        () => UnavailablePeriod.fromJson(
          _period('2026-12-09T01:30:00', '2026-12-09T02:30:00'),
        ),
        throwsFormatException,
      );
    });
  });

  group('scheduling timezone resolution', () {
    const explicitZones = <String>[
      'Asia/Yangon',
      'UTC',
      'GMT',
      'America/New_York',
      'Asia/Kolkata',
    ];

    test(
      'top-level CondoService timezone is authoritative; absent is Yangon',
      () {
        const defaultZone = 'Asia/Yangon';

        expect(CondoService(id: kServiceId, name: 'x').timezone, defaultZone);
        expect(
          CondoService.fromJson(<String, dynamic>{
            'id': kServiceId,
            'name': 'x',
          }).timezone,
          defaultZone,
        );
        expect(
          CondoService.fromJson(<String, dynamic>{
            'id': kServiceId,
            'name': 'x',
            'timezone': null,
          }).timezone,
          defaultZone,
        );
        expect(
          CondoService.fromJson(<String, dynamic>{
            'id': kServiceId,
            'name': 'x',
            'timezone': '   ',
          }).timezone,
          defaultZone,
        );

        for (final zone in explicitZones) {
          expect(
            CondoService.fromJson(<String, dynamic>{
              'id': kServiceId,
              'name': 'x',
              'timezone': zone,
            }).timezone,
            zone,
          );
        }

        // The availability payload's timezone describes API timestamps only.
        expect(
          CondoService.fromJson(<String, dynamic>{
            'id': kServiceId,
            'name': 'x',
            'timezone': 'UTC',
            'availability': <String, dynamic>{'timezone': 'Asia/Yangon'},
          }).timezone,
          'UTC',
        );
        expect(
          CondoService.fromJson(<String, dynamic>{
            'id': kServiceId,
            'name': 'x',
            'availability': <String, dynamic>{'timezone': 'UTC'},
          }).timezone,
          defaultZone,
        );
      },
    );

    test('controller keeps explicit zones and defaults unknown to Yangon', () {
      expect(CondoServiceController.defaultSchedulingTimezone, 'Asia/Yangon');

      CondoServiceController controller() =>
          CondoServiceController(CondoServiceUseCases(_Repo(kPeriods)));

      for (final zone in explicitZones) {
        final c = controller();
        c.selectedService.value = serviceIn(zone);
        expect(c.schedulingTimezone, zone, reason: zone);
      }

      for (final zone in <String>['', '   ', 'Not/AZone']) {
        final c = controller();
        c.selectedService.value = serviceIn(zone);
        expect(c.schedulingTimezone, 'Asia/Yangon', reason: '"$zone"');
      }
    });

    test('endpoint timezone metadata never drives scheduling or calendar', () {
      expect(kPeriods.timezone, 'UTC');

      final c = CondoServiceController(CondoServiceUseCases(_Repo(kPeriods)));
      c.selectedService.value = serviceIn(kServiceTimezone);
      // Endpoint metadata says UTC; scheduling must stay Asia/Yangon.
      c.unavailablePeriods.value = kPeriods;
      expect(c.schedulingTimezone, kServiceTimezone);
      expect(
        c.visibleMonth.value,
        ServiceScheduling.firstOfMonth(
          ServiceScheduling.todayInTimezone(kServiceTimezone),
        ),
      );

      final utcService = CondoServiceController(
        CondoServiceUseCases(_Repo(kPeriods)),
      );
      utcService.selectedService.value = serviceIn('UTC');
      utcService.unavailablePeriods.value = ServiceUnavailablePeriods(
        serviceId: kServiceId,
        timezone: 'Asia/Yangon',
        periods: const <UnavailablePeriod>[],
      );
      expect(utcService.schedulingTimezone, 'UTC');
    });

    test('local date grouping uses the scheduling timezone', () {
      // 18:00Z is already Dec 9 in Yangon (00:00) but still Dec 8 in UTC.
      final boundary = DateTime.utc(2026, 12, 8, 18);
      expect(
        ServiceScheduling.dateKey(
          ServiceScheduling.todayInTimezone(kServiceTimezone, boundary),
        ),
        '2026-12-09',
      );
      expect(
        ServiceScheduling.dateKey(
          ServiceScheduling.todayInTimezone('UTC', boundary),
        ),
        '2026-12-08',
      );
    });
  });

  group('slot availability', () {
    test('exact rbt_4 response matches every date', () {
      kExpectedBlocked.forEach((date, expectedBlocked) {
        final parts = date.split('-').map(int.parse).toList();
        final slots = slotsFor(DateTime(parts[0], parts[1], parts[2]));
        expect(slots.length, 9, reason: date);
        expect(blockedIds(slots), expectedBlocked, reason: '$date blocked');
        expect(
          availableIds(slots),
          List<int>.generate(
            9,
            (id) => id,
          ).where((id) => !expectedBlocked.contains(id)).toList(),
          reason: '$date available',
        );
        expect(slots.first.startTime, '08:00');
        expect(slots.first.endTime, '09:00');
        expect(slots.last.startTime, '16:00');
        expect(slots.last.endTime, '17:00');
      });

      final rendered = slotsFor(DateTime(2026, 12, 10));
      expect(
        rendered.map(ServiceScheduling.slotLabel).toList(),
        kRenderedSlots,
      );
      expect(rendered.map(ServiceScheduling.slotEndLabel).toList(), <String>[
        '09:00 AM',
        '10:00 AM',
        '11:00 AM',
        '12:00 PM',
        '01:00 PM',
        '02:00 PM',
        '03:00 PM',
        '04:00 PM',
        '05:00 PM',
      ]);
    });

    test('Dec 9 partial periods disable 08:00, 09:00, 10:00 and 12:00', () {
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      expect(blockedIds(dec9), <int>[0, 1, 2, 4]);
      expect(availableIds(dec9), <int>[3, 5, 6, 7, 8]);
      expect(ServiceScheduling.availableSlotCount(dec9), 5);
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec9,
          ServiceTimePeriod.morning,
        ),
        1,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec9,
          ServiceTimePeriod.afternoon,
        ),
        4,
      );

      const expected = <String, bool>{
        '08:00 AM': false,
        '09:00 AM': false,
        '10:00 AM': false,
        '11:00 AM': true,
        '12:00 PM': false,
        '01:00 PM': true,
        '02:00 PM': true,
        '03:00 PM': true,
        '04:00 PM': true,
      };
      for (final slot in dec9) {
        expect(
          expected[ServiceScheduling.slotLabel(slot)],
          slot.isAvailable,
          reason: ServiceScheduling.slotLabel(slot),
        );
        expect(ServiceScheduling.slotIsSelectable(slot), slot.isAvailable);
      }

      // The UTC instants convert to exactly these Yangon wall-clock ranges.
      final yangon = tz.getLocation(kServiceTimezone);
      final dec9Periods = kPeriods.periods
          .where(
            (p) =>
                !p.start.isBefore(DateTime.utc(2026, 12, 9)) &&
                p.start.isBefore(DateTime.utc(2026, 12, 10)),
          )
          .toList();
      expect(dec9Periods.length, 2);
      final local = dec9Periods
          .map(
            (p) =>
                '${tz.TZDateTime.from(p.start, yangon).hour}:'
                '${tz.TZDateTime.from(p.start, yangon).minute.toString().padLeft(2, '0')}-'
                '${tz.TZDateTime.from(p.end, yangon).hour}:'
                '${tz.TZDateTime.from(p.end, yangon).minute.toString().padLeft(2, '0')}',
          )
          .toList();
      expect(local, <String>['8:00-10:30', '12:00-13:00']);
    });

    test('Dec 10 and Dec 17 partial-day availability', () {
      final dec10 = slotsFor(DateTime(2026, 12, 10));
      expect(blockedIds(dec10), <int>[0, 4, 8]);
      expect(ServiceScheduling.availableSlotCount(dec10), 6);
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec10,
          ServiceTimePeriod.morning,
        ),
        3,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec10,
          ServiceTimePeriod.afternoon,
        ),
        3,
      );

      final dec17 = slotsFor(DateTime(2026, 12, 17));
      expect(blockedIds(dec17), <int>[4]);
      expect(ServiceScheduling.availableSlotCount(dec17), 8);
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec17,
          ServiceTimePeriod.morning,
        ),
        4,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec17,
          ServiceTimePeriod.afternoon,
        ),
        4,
      );

      final calendar = ServiceScheduling.buildMonthCalendar(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 1),
        now: kNow,
        unavailablePeriods: kPeriods.periods,
        timezone: kServiceTimezone,
      );
      expect(
        calendar
            .singleWhere((day) => day.key == '2026-12-10')
            .hasAvailableSlots,
        isTrue,
      );
      expect(
        calendar
            .singleWhere((day) => day.key == '2026-12-17')
            .hasAvailableSlots,
        isTrue,
      );
      expect(
        calendar
            .singleWhere((day) => day.key == '2026-12-11')
            .hasAvailableSlots,
        isFalse,
      );
    });

    test('fully unavailable date disables all nine slots', () {
      final dec11 = slotsFor(DateTime(2026, 12, 11));
      expect(blockedIds(dec11), List<int>.generate(9, (id) => id));
      expect(ServiceScheduling.availableSlotCount(dec11), 0);
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec11,
          ServiceTimePeriod.morning,
        ),
        0,
      );
      expect(
        ServiceScheduling.availableCountForPeriod(
          dec11,
          ServiceTimePeriod.afternoon,
        ),
        0,
      );
      expect(dec11.every((slot) => !slot.isAvailable), isTrue);
    });

    test('no double conversion and device timezone independence', () {
      // In Yangon, Dec 10's 09:30-10:30Z period is 16:00-17:00 local.
      final yangon = tz.getLocation(kServiceTimezone);
      final period = kPeriods.periods.singleWhere(
        (p) => p.start == DateTime.utc(2026, 12, 10, 9, 30),
      );
      final local = tz.TZDateTime.from(period.start, yangon);
      expect(local.hour, 16);
      expect(local.minute, 0);
      expect(local.timeZoneOffset, const Duration(hours: 6, minutes: 30));

      // If the UTC instants were treated as Yangon wall time (or converted
      // twice), Dec 10 would block different slots.
      expect(
        blockedIds(slotsFor(DateTime(2026, 12, 10), timezone: 'UTC')),
        <int>[1, 2],
      );

      final original = tz.local;
      addTearDown(() => tz.setLocalLocation(original));
      ServiceScheduling.isSupportedTimezone('America/New_York');
      tz.setLocalLocation(tz.getLocation('America/New_York'));
      expect(blockedIds(slotsFor(DateTime(2026, 12, 9))), <int>[0, 1, 2, 4]);
    });

    test('midnight-crossing periods block only the overlapping slots', () {
      // 23:30 Dec 8 -> 08:30 Dec 9 in Yangon.
      final crossing = <UnavailablePeriod>[
        UnavailablePeriod(
          start: DateTime.utc(2026, 12, 8, 17),
          end: DateTime.utc(2026, 12, 9, 2),
        ),
      ];
      expect(
        blockedIds(slotsFor(DateTime(2026, 12, 8), periods: crossing)),
        isEmpty,
      );
      expect(
        blockedIds(slotsFor(DateTime(2026, 12, 9), periods: crossing)),
        <int>[0],
      );
      expect(
        blockedIds(slotsFor(DateTime(2026, 12, 10), periods: crossing)),
        isEmpty,
      );

      // Half-open: 09:00-10:00 Yangon blocks only the 09:00 slot.
      final boundary = <UnavailablePeriod>[
        UnavailablePeriod(
          start: DateTime.utc(2026, 12, 9, 2, 30),
          end: DateTime.utc(2026, 12, 9, 3, 30),
        ),
      ];
      expect(
        blockedIds(slotsFor(DateTime(2026, 12, 9), periods: boundary)),
        <int>[1],
      );
    });
  });

  group('booking time settings', () {
    test('parses only duration_minutes and the working window', () {
      final settings = ServiceBookingTimeSettings.fromJson(<String, dynamic>{
        'duration_minutes': 120,
        'availability_start_time': '08:00',
        'availability_end_time': '17:00',
        'slot_duration_minutes': 30,
      });
      expect(settings.durationMinutes, 120);
      expect(settings.availabilityStartTime, '08:00');
      expect(settings.availabilityEndTime, '17:00');

      final service = CondoService.fromJson(<String, dynamic>{
        'id': 'rbt_5',
        'name': 'Deep clean',
        'estimated_duration_minutes': 15,
        'booking_time_settings': <String, dynamic>{
          'duration_minutes': 120,
          'availability_start_time': '08:00',
          'availability_end_time': '17:00',
          'slot_duration_minutes': 30,
        },
      });
      // estimated_duration_minutes is still parsed for its own uses, but the
      // booking schedule comes from booking_time_settings only.
      expect(service.estimatedDurationMinutes, 15);
      expect(service.bookingTimeSettings?.durationMinutes, 120);
      expect(service.toJson()['booking_time_settings'], <String, dynamic>{
        'duration_minutes': 120,
        'availability_start_time': '08:00',
        'availability_end_time': '17:00',
      });

      final missing = ServiceBookingTimeSettings.fromJson(<String, dynamic>{});
      expect(missing.durationMinutes, isNull);
      expect(missing.availabilityStartTime, isNull);
      expect(missing.availabilityEndTime, isNull);
    });

    test('120-minute duration generates four slots from 08:00 to 17:00', () {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 120,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 10),
      );

      expect(slots.length, 4);
      expect(slots.map((s) => '${s.startTime}-${s.endTime}').toList(), <String>[
        '08:00-10:00',
        '10:00-12:00',
        '12:00-14:00',
        '14:00-16:00',
      ]);
      expect(slots.map(ServiceScheduling.slotLabel).toList(), <String>[
        '08:00 AM',
        '10:00 AM',
        '12:00 PM',
        '02:00 PM',
      ]);
      expect(slots.map(ServiceScheduling.slotEndLabel).toList(), <String>[
        '10:00 AM',
        '12:00 PM',
        '02:00 PM',
        '04:00 PM',
      ]);
      expect(slots.map((s) => s.id).toList(), <int>[0, 1, 2, 3]);
      expect(
        slots.every((s) => ServiceScheduling.slotEndMinutes(s)! <= 17 * 60),
        isTrue,
      );
      expect(ServiceScheduling.bookingSlotValue(slots.first), '08:00 - 10:00');
    });

    test('60-minute duration generates nine slots from 08:00 to 17:00', () {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 60,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 10),
      );

      expect(slots.length, 9);
      expect(slots.first.startTime, '08:00');
      expect(slots.first.endTime, '09:00');
      expect(slots.last.startTime, '16:00');
      expect(slots.last.endTime, '17:00');
      expect(slots.map(ServiceScheduling.slotLabel).toList(), kRenderedSlots);
    });

    test('90-minute duration never finishes after 17:00', () {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 90,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 10),
      );

      expect(slots.length, 6);
      expect(slots.map((s) => '${s.startTime}-${s.endTime}').toList(), <String>[
        '08:00-09:30',
        '09:30-11:00',
        '11:00-12:30',
        '12:30-14:00',
        '14:00-15:30',
        '15:30-17:00',
      ]);
      expect(
        slots.every((s) => ServiceScheduling.slotEndMinutes(s)! <= 17 * 60),
        isTrue,
      );
    });

    test('non-divisible window keeps only complete slots', () {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 100,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 10),
      );

      // 08:00, 09:40, 11:20, 13:00, 14:40 start; 16:40 would end 18:20.
      expect(slots.length, 5);
      expect(slots.last.startTime, '14:40');
      expect(slots.last.endTime, '16:20');
      expect(
        slots.every((s) => ServiceScheduling.slotEndMinutes(s)! <= 17 * 60),
        isTrue,
      );
    });

    test('invalid settings generate no slots instead of defaults', () {
      List<ServiceTimeSlot> generate(CondoService service) =>
          slotsForService(service, DateTime(2026, 12, 10), periods: const []);

      expect(
        generate(
          serviceWithSettings(
            durationMinutes: 600,
            startTime: '08:00',
            endTime: '17:00',
          ),
        ),
        isEmpty,
      );
      expect(
        generate(serviceWithSettings(startTime: '08:00', endTime: '17:00')),
        isEmpty,
      );
      expect(
        generate(serviceWithSettings(durationMinutes: 60, endTime: '17:00')),
        isEmpty,
      );
      expect(
        generate(
          serviceWithSettings(
            durationMinutes: 60,
            startTime: '8am',
            endTime: '17:00',
          ),
        ),
        isEmpty,
      );
      expect(
        generate(
          serviceWithSettings(
            durationMinutes: 60,
            startTime: '08:00',
            endTime: '25:00',
          ),
        ),
        isEmpty,
      );
      expect(
        generate(
          serviceWithSettings(
            durationMinutes: 60,
            startTime: '17:00',
            endTime: '08:00',
          ),
        ),
        isEmpty,
      );
      expect(
        generate(
          serviceWithSettings(
            durationMinutes: 0,
            startTime: '08:00',
            endTime: '17:00',
          ),
        ),
        isEmpty,
      );
      expect(
        generate(
          serviceWithSettings(
            durationMinutes: -30,
            startTime: '08:00',
            endTime: '17:00',
          ),
        ),
        isEmpty,
      );
      expect(generate(serviceWithSettings()), isEmpty);
    });

    test('unavailable periods disable 120-minute slots by overlap', () {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 120,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 9),
      );

      // 01:30-04:00Z = 08:00-10:30 (slots 0 and 1), 05:30-06:30Z = 12:00-13:00
      // (slot 2). Nothing overlaps 14:00-16:00.
      expect(blockedIds(slots), <int>[0, 1, 2]);
      expect(availableIds(slots), <int>[3]);
    });

    test('services with different settings generate different slots', () {
      final four = slotsForService(
        serviceWithSettings(
          id: 'rbt_5',
          durationMinutes: 120,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 9),
      );
      final nine = slotsForService(
        serviceWithSettings(
          id: 'rbt_4',
          durationMinutes: 60,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 9),
      );

      expect(four.length, 4);
      expect(nine.length, 9);

      final shorterDay = slotsForService(
        serviceWithSettings(
          id: 'rbt_6',
          durationMinutes: 60,
          startTime: '09:00',
          endTime: '15:00',
        ),
        DateTime(2026, 12, 9),
      );
      expect(shorterDay.length, 6);
      expect(shorterDay.first.startTime, '09:00');
      expect(shorterDay.last.endTime, '15:00');
    });
  });

  group('endpoint data flow', () {
    test(
      'remote data source requests rbt_4 and preserves service_id',
      () async {
        final api = _FakeApiService(kRbt4Response);
        final datasource = CondoServiceRemoteDataSource(api);

        final loaded = await datasource.getUnavailablePeriods(kServiceId);

        expect(api.requestedPath, '/services/rbt_4/unavailable-periods');
        expect(
          api.requestedPath,
          ApiEndPoints.serviceUnavailablePeriods(kServiceId),
        );
        expect(loaded.serviceId, kServiceId);
        expect(loaded.timezone, 'UTC');
      },
    );

    test('repository and controller keep the string service id', () async {
      final api = _FakeApiService(kRbt4Response);
      final repository = CondoServiceRepositoryImpl(
        remoteDataSource: CondoServiceRemoteDataSource(api),
        localDataSource: CondoServiceLocalDataSource(),
      );
      final controller = CondoServiceController(
        CondoServiceUseCases(repository),
      );

      controller.selectService(serviceIn(kServiceTimezone));
      await controller.refreshAvailability();

      expect(api.requestedPath, '/services/rbt_4/unavailable-periods');
      expect(controller.isAvailabilityReady, isTrue);
      expect(controller.schedulingTimezone, kServiceTimezone);
      expect(controller.unavailablePeriods.value?.serviceId, kServiceId);
      expect(controller.unavailablePeriods.value?.periods.length, 17);
    });

    // Pinned to the supplied Dec 2026 API response: the controller uses the
    // real clock, so this scenario only exists while Dec 8 is today/future.
    final dec8 = DateTime(2026, 12, 8);
    test(
      'Dec 8 full-day period is applied and survives a refresh',
      () async {
        final controller = CondoServiceController(
          CondoServiceUseCases(_Repo(kPeriods)),
        );
        controller.selectService(serviceIn(kServiceTimezone));
        await controller.refreshAvailability();

        // Initialization picks the first date with availability, so the fully
        // unavailable Dec 8 is skipped rather than dropped.
        expect(controller.selectedDateKey.value, '2026-12-09');

        // The Dec 8 period is in the exact list handed to slot generation.
        expect(
          controller.schedulingUnavailablePeriods!.any(
            (p) =>
                p.start == DateTime.utc(2026, 12, 8, 1, 30) &&
                p.end == DateTime.utc(2026, 12, 8, 10, 30),
          ),
          isTrue,
        );

        controller.onDateSelected(dec8);
        expect(controller.selectedDate.value, dec8);
        expect(controller.selectedDateKey.value, '2026-12-08');
        expect(controller.selectedDateSlots.length, 9);
        expect(
          controller.selectedDateSlots.every((slot) => !slot.isAvailable),
          isTrue,
        );
        expect(controller.selectedDateAvailableCount, 0);
        expect(
          controller.availableCountForPeriod(ServiceTimePeriod.morning),
          0,
        );
        expect(
          controller.availableCountForPeriod(ServiceTimePeriod.afternoon),
          0,
        );

        // A later response must not overwrite the still-valid Dec 8 selection.
        await controller.refreshAvailability();
        expect(controller.selectedDateKey.value, '2026-12-08');
        expect(controller.selectedDateAvailableCount, 0);

        controller.onDateSelected(DateTime(2026, 12, 9));
        final dec9 = controller.selectedDateSlots;
        expect(blockedIds(dec9), <int>[0, 1, 2, 4]);
        expect(availableIds(dec9), <int>[3, 5, 6, 7, 8]);
        expect(ServiceScheduling.availableSlotCount(dec9), 5);
        expect(
          ServiceScheduling.availableCountForPeriod(
            dec9,
            ServiceTimePeriod.morning,
          ),
          1,
        );
        expect(
          ServiceScheduling.availableCountForPeriod(
            dec9,
            ServiceTimePeriod.afternoon,
          ),
          4,
        );
      },
      skip: ServiceScheduling.isPastInTimezone(dec8, kServiceTimezone)
          ? 'pinned to the Dec 2026 API fixture'
          : false,
    );
    test('switching services updates slots for the new settings', () async {
      final controller = CondoServiceController(
        CondoServiceUseCases(_Repo(kPeriods)),
      );
      controller.selectService(
        serviceWithSettings(
          id: 'rbt_5',
          durationMinutes: 120,
          startTime: '08:00',
          endTime: '17:00',
        ),
      );
      await controller.refreshAvailability();
      controller.selectedDate.value = DateTime(2026, 12, 9);
      expect(controller.selectedDateSlots.length, 4);

      controller.selectService(
        serviceWithSettings(
          id: 'rbt_4',
          durationMinutes: 60,
          startTime: '08:00',
          endTime: '17:00',
        ),
      );
      await controller.refreshAvailability();
      controller.selectedDate.value = DateTime(2026, 12, 9);
      expect(controller.selectedDateSlots.length, 9);
    });
  });

  group('ServiceTimeSlotSection', () {
    testWidgets(
      'renders Dec 9 availability and disabled slots are not tappable',
      (tester) async {
        final selected = <ServiceTimeSlot>[];
        final dec9 = slotsFor(DateTime(2026, 12, 9));

        await _pumpSlotSection(
          tester,
          dec9,
          ServiceTimePeriod.morning,
          date: DateTime(2026, 12, 9),
          onSlotSelected: selected.add,
        );
        expect(find.text('Dec 9, 2026 · 5 available'), findsOneWidget);
        expect(find.text('1'), findsOneWidget); // Morning count
        expect(find.text('4'), findsOneWidget); // Afternoon count
        _expectBlocked(tester, '08:00 AM – 09:00 AM');
        _expectBlocked(tester, '09:00 AM – 10:00 AM');
        _expectBlocked(tester, '10:00 AM – 11:00 AM');
        _expectAvailable(tester, '11:00 AM – 12:00 PM');

        await tester.tap(find.text('08:00 AM – 09:00 AM'));
        await tester.pump();
        expect(selected, isEmpty);

        await _pumpSlotSection(
          tester,
          dec9,
          ServiceTimePeriod.afternoon,
          date: DateTime(2026, 12, 9),
          onSlotSelected: selected.add,
        );
        _expectBlocked(tester, '12:00 PM – 01:00 PM');
        _expectAvailable(tester, '01:00 PM – 02:00 PM');
        _expectAvailable(tester, '02:00 PM – 03:00 PM');
        _expectAvailable(tester, '03:00 PM – 04:00 PM');
        _expectAvailable(tester, '04:00 PM – 05:00 PM');

        await tester.tap(find.text('12:00 PM – 01:00 PM'));
        await tester.pump();
        expect(selected, isEmpty);
      },
    );

    testWidgets('fully unavailable date renders nine disabled slots', (
      tester,
    ) async {
      final dec11 = slotsFor(DateTime(2026, 12, 11));
      await _pumpSlotSection(
        tester,
        dec11,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 11),
      );
      expect(find.text('Dec 11, 2026 · 0 available'), findsOneWidget);
      for (final label in kRenderedSlotRanges) {
        _expectBlocked(tester, label);
      }
    });
    testWidgets('renders 120-minute slot ranges', (tester) async {
      final slots = slotsForService(
        serviceWithSettings(
          durationMinutes: 120,
          startTime: '08:00',
          endTime: '17:00',
        ),
        DateTime(2026, 12, 10),
      );

      await _pumpSlotSection(
        tester,
        slots,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 10),
      );
      expect(find.text('Dec 10, 2026 · 2 available'), findsOneWidget);
      _expectBlocked(tester, '08:00 AM – 10:00 AM');
      _expectAvailable(tester, '10:00 AM – 12:00 PM');

      await _pumpSlotSection(
        tester,
        slots,
        ServiceTimePeriod.afternoon,
        date: DateTime(2026, 12, 10),
      );
      _expectBlocked(tester, '12:00 PM – 02:00 PM');
      _expectAvailable(tester, '02:00 PM – 04:00 PM');
    });

    testWidgets('unavailable slots are visible by default', (tester) async {
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
      );

      expect(tester.widget<Switch>(_unavailableToggle()).value, isTrue);
      _expectBlocked(tester, '08:00 AM – 09:00 AM');
      _expectAvailable(tester, '11:00 AM – 12:00 PM');
    });

    testWidgets('hiding unavailable slots removes them from the grid', (
      tester,
    ) async {
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
      );

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();

      expect(find.text('08:00 AM – 09:00 AM'), findsNothing);
      expect(find.text('09:00 AM – 10:00 AM'), findsNothing);
      expect(find.text('10:00 AM – 11:00 AM'), findsNothing);
      _expectAvailable(tester, '11:00 AM – 12:00 PM');
    });

    testWidgets('showing unavailable slots again restores them', (
      tester,
    ) async {
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
      );

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();
      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(_unavailableToggle()).value, isTrue);
      _expectBlocked(tester, '08:00 AM – 09:00 AM');
    });

    testWidgets('available slots stay selectable in both modes', (
      tester,
    ) async {
      final selected = <ServiceTimeSlot>[];
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
        onSlotSelected: selected.add,
      );

      await tester.tap(find.text('11:00 AM – 12:00 PM'));
      await tester.pump();
      expect(selected, hasLength(1));

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();
      await tester.tap(find.text('11:00 AM – 12:00 PM'));
      await tester.pump();

      expect(selected, hasLength(2));
      expect(selected.every((slot) => slot.isAvailable), isTrue);
    });

    testWidgets('hidden unavailable slots cannot be selected', (tester) async {
      final selected = <ServiceTimeSlot>[];
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
        onSlotSelected: selected.add,
      );

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();

      expect(find.text('08:00 AM – 09:00 AM'), findsNothing);
      await tester.tap(find.text('11:00 AM – 12:00 PM'));
      await tester.pump();
      expect(selected.any((slot) => !slot.isAvailable), isFalse);
    });

    testWidgets('all-unavailable date shows an empty state when hidden', (
      tester,
    ) async {
      final dec11 = slotsFor(DateTime(2026, 12, 11));
      await _pumpSlotSection(
        tester,
        dec11,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 11),
      );
      for (final label in kRenderedSlotRanges) {
        _expectBlocked(tester, label);
      }

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();

      expect(find.text('No available time slots'), findsOneWidget);
      expect(
        find.textContaining('Every time on this date is unavailable'),
        findsOneWidget,
      );
      for (final label in kRenderedSlotRanges) {
        expect(find.text(label), findsNothing);
      }

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();
      for (final label in kRenderedSlotRanges) {
        _expectBlocked(tester, label);
      }
    });

    testWidgets('toggle is hidden when every slot is available', (
      tester,
    ) async {
      final allAvailable = slotsFor(DateTime(2026, 12, 9), periods: const []);
      await _pumpSlotSection(
        tester,
        allAvailable,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
      );

      expect(_unavailableToggle(), findsNothing);
    });

    testWidgets('switching dates updates the grid and keeps toggle state', (
      tester,
    ) async {
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
      );
      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(_unavailableToggle()).value, isFalse);

      final dec10 = slotsFor(DateTime(2026, 12, 10));
      await _pumpSlotSection(
        tester,
        dec10,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 10),
      );

      expect(find.textContaining('Dec 10, 2026'), findsOneWidget);
      expect(tester.widget<Switch>(_unavailableToggle()).value, isFalse);
      final shown = dec10
          .where(
            (slot) =>
                slot.isAvailable &&
                ServiceScheduling.periodForSlot(slot) ==
                    ServiceTimePeriod.morning,
          )
          .map(_slotRangeLabel);
      for (final label in shown) {
        expect(find.text(label), findsOneWidget);
      }
      final hidden = dec10
          .where((slot) => !slot.isAvailable)
          .map(_slotRangeLabel);
      for (final label in hidden) {
        expect(find.text(label), findsNothing);
      }
    });

    testWidgets('toggling visibility does not trigger data callbacks', (
      tester,
    ) async {
      var retries = 0;
      var periodChanges = 0;
      var selections = 0;
      final dec9 = slotsFor(DateTime(2026, 12, 9));
      await _pumpSlotSection(
        tester,
        dec9,
        ServiceTimePeriod.morning,
        date: DateTime(2026, 12, 9),
        onRetry: () => retries++,
        onPeriodChanged: (_) => periodChanges++,
        onSlotSelected: (_) => selections++,
      );

      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();
      await tester.tap(_unavailableToggle());
      await tester.pumpAndSettle();

      expect(retries, 0);
      expect(periodChanges, 0);
      expect(selections, 0);
    });
  });

  group('date selection', () {
    testWidgets('fully unavailable Dec 8 stays selectable', (tester) async {
      final picked = <DateTime>[];
      await _pumpHorizontalPicker(tester, onDateSelected: picked.add);

      final card = find.byKey(const Key('service-horizontal-day-2026-12-08'));
      expect(card, findsOneWidget);
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pump();

      expect(picked, <DateTime>[DateTime(2026, 12, 8)]);
    });
  });

  group('Drift cache parity', () {
    test(
      'ApiCacheStore round-trip keeps service_id, metadata and UTC instants',
      () async {
        final db = await _openTempCache();
        final store = ApiCacheStore(db);
        const key = 'services:unavailable-periods:rbt_4';

        await store.save(key: key, payload: kPeriods.toJson());
        final entry = await store.read(key);
        expect(entry, isNotNull);

        final restored = ServiceUnavailablePeriods.fromJson(
          jsonDecode(entry!.payloadJson),
        );
        final fresh = kPeriods;
        expect(restored.serviceId, fresh.serviceId);
        expect(restored.timezone, fresh.timezone);
        expect(restored.periods.length, fresh.periods.length);
        for (var i = 0; i < fresh.periods.length; i++) {
          expect(restored.periods[i].start, fresh.periods[i].start);
          expect(restored.periods[i].end, fresh.periods[i].end);
          expect(restored.periods[i].start.isUtc, isTrue);
          expect(restored.periods[i].end.isUtc, isTrue);
        }

        // The service timezone survives the same cache round-trip.
        const catalogueKey = 'services:catalogue';
        await store.save(
          key: catalogueKey,
          payload: <String, dynamic>{
            'items': <dynamic>[serviceIn(kServiceTimezone).toJson()],
          },
        );
        final catalogue = await store.read(catalogueKey);
        final serviceJson =
            (jsonDecode(catalogue!.payloadJson)['items'] as List).single
                as Map<String, dynamic>;
        expect(CondoService.fromJson(serviceJson).timezone, kServiceTimezone);
        final restoredService = CondoService.fromJson(serviceJson);
        expect(restoredService.bookingTimeSettings?.durationMinutes, 60);
        expect(
          restoredService.bookingTimeSettings?.availabilityStartTime,
          '08:00',
        );
        expect(
          restoredService.bookingTimeSettings?.availabilityEndTime,
          '17:00',
        );
      },
    );
  });
}

Future<AppCacheDatabase> _openTempCache() async {
  final dir = await Directory.systemTemp.createTemp('resident_condo_cache_');
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'getApplicationDocumentsDirectory') return dir.path;
    return null;
  });
  addTearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  final db = AppCacheDatabase();
  addTearDown(db.close);
  return db;
}

Future<void> _pumpHorizontalPicker(
  WidgetTester tester, {
  required ValueChanged<DateTime> onDateSelected,
}) async {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(1000, 1400),
      builder: (context, _) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HorizontalDateCardPicker(
              service: serviceIn(kServiceTimezone),
              selectedDate: null,
              visibleMonth: DateTime(2026, 12, 1),
              today: DateTime(2026, 12, 8),
              unavailablePeriods: kPeriods.periods,
              timezone: kServiceTimezone,
              onPreviousMonth: () {},
              onNextMonth: () {},
              onDateSelected: onDateSelected,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpSlotSection(
  WidgetTester tester,
  List<ServiceTimeSlot> slots,
  ServiceTimePeriod period, {
  DateTime? date,
  ValueChanged<ServiceTimeSlot>? onSlotSelected,
  ValueChanged<ServiceTimePeriod>? onPeriodChanged,
  VoidCallback? onRetry,
}) async {
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(1000, 1400),
      builder: (context, _) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ServiceTimeSlotSection(
              isLoading: false,
              error: null,
              selectedDateLabel: ServiceScheduling.formatDate(
                date ?? DateTime(2026, 12, 10),
              ),
              allSlots: slots,
              period: period,
              selectedSlotId: null,
              onPeriodChanged: onPeriodChanged ?? (_) {},
              onSlotSelected: onSlotSelected ?? (_) {},
              onRetry: onRetry ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _inkFor(WidgetTester tester, String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;

bool _struckThrough(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style?.decoration ==
    TextDecoration.lineThrough;

void _expectBlocked(WidgetTester tester, String label) {
  expect(find.text(label), findsOneWidget, reason: '$label rendered');
  expect(
    tester.widget<InkWell>(_inkFor(tester, label)).onTap,
    isNull,
    reason: '$label disabled',
  );
  expect(
    _struckThrough(tester, label),
    isTrue,
    reason: '$label struck through',
  );
}

void _expectAvailable(WidgetTester tester, String label) {
  expect(find.text(label), findsOneWidget, reason: '$label rendered');
  expect(
    tester.widget<InkWell>(_inkFor(tester, label)).onTap,
    isNotNull,
    reason: '$label enabled',
  );
  expect(
    _struckThrough(tester, label),
    isFalse,
    reason: '$label not struck through',
  );
}

Finder _unavailableToggle() => find.byKey(const Key('show-unavailable-slots'));

String _slotRangeLabel(ServiceTimeSlot slot) {
  final start = ServiceScheduling.slotLabel(slot);
  final end = ServiceScheduling.slotEndLabel(slot);
  return end.isEmpty ? start : '$start – $end';
}

class _Repo extends Fake implements CondoServiceRepository {
  _Repo(this.loaded);

  final ServiceUnavailablePeriods loaded;

  @override
  Future<ServiceUnavailablePeriods> getUnavailablePeriods(String id) async =>
      loaded;
}

class _FakeApiService extends Fake implements DioApiService {
  _FakeApiService(this.payload);

  final Object? payload;
  String? requestedPath;

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    requestedPath = path;
    if (parse != null) return parse(payload);
    return payload as T;
  }
}
