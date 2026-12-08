import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/repositories/condo_service_repository.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/domain/usecases/condo_service_usecases.dart';
import 'package:test/features/services/presentation/controllers/condo_service_controller.dart';

/// `GET /services/{id}/unavailable-periods` payload from the investigation.
const Map<String, dynamic> kDecember7ApiResponse = <String, dynamic>{
  'service_id': 1,
  'timezone': 'UTC', // API timestamps are UTC instants...
  'unavailable_periods': <dynamic>[
    <String, dynamic>{
      'start': '2026-12-04T17:30:00+00:00',
      'end': '2026-12-07T01:30:00+00:00',
      'reason': 'No available service provider',
    },
    <String, dynamic>{
      'start': '2026-12-07T03:30:00+00:00',
      'end': '2026-12-07T06:30:00+00:00',
      'reason': 'No available service provider',
    },
    <String, dynamic>{
      'start': '2026-12-07T10:30:00+00:00',
      'end': '2026-12-08T02:30:00+00:00',
      'reason': 'No available service provider',
    },
  ],
};

const String kServiceTimezone = 'Asia/Yangon'; // UTC+6:30, no DST

List<UnavailablePeriod> periodsFrom(Map<String, dynamic> json) =>
    ServiceUnavailablePeriods.fromJson(json).periods;

CondoService serviceIn(String timezone) =>
    CondoService(id: 1, name: 'Deep clean', timezone: timezone);

void main() {
  // Well before December 7 so the independent `past` filter never fires.
  final beforeDecember7 = DateTime.utc(2026, 12, 1);

  group('December 7, 2026 — 6 available / 3 unavailable', () {
    test('API timezone UTC + configured service Asia/Yangon -> 6 available',
        () {
      final periods = periodsFrom(kDecember7ApiResponse);
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: periods,
        timezone: kServiceTimezone, // effective schedulingTimezone
        now: beforeDecember7,
      );

      expect(slots.length, 9);
      expect(ServiceScheduling.availableSlotCount(slots), 6);

      String avail(int id) => slots[id].isAvailable ? 'available' : 'unavailable';
      expect(
        List<String>.generate(9, avail),
        <String>[
          'available', // 08:00-09:00
          'available', // 09:00-10:00
          'unavailable', // 10:00-11:00
          'unavailable', // 11:00-12:00
          'unavailable', // 12:00-13:00
          'available', // 13:00-14:00
          'available', // 14:00-15:00
          'available', // 15:00-16:00
          'available', // 16:00-17:00
        ],
      );
      expect(
        slots.map((s) => '${s.startTime}-${s.endTime}').toList(),
        <String>[
          '08:00-09:00', '09:00-10:00', '10:00-11:00', '11:00-12:00',
          '12:00-13:00', '13:00-14:00', '14:00-15:00', '15:00-16:00',
          '16:00-17:00',
        ],
      );
    });

    test('effective UTC reproduces the bug (guard)', () {
      final slots = ServiceScheduling.slotsForDate(
        serviceIn('UTC'),
        DateTime(2026, 12, 7),
        unavailablePeriods: periodsFrom(kDecember7ApiResponse),
        timezone: 'UTC',
        now: beforeDecember7,
      );
      expect(ServiceScheduling.availableSlotCount(slots), 2); // 08:00 & 09:00 UTC
    });
  });

  group('schedulingTimezone precedence', () {
    CondoServiceController controllerFor(CondoService service) {
      final controller =
          CondoServiceController(CondoServiceUseCases(_FakeRepo()));
      controller.selectedService.value = service;
      return controller;
    }

    test('configured service timezone wins over API unavailable timezone',
        () {
      final c = controllerFor(serviceIn(kServiceTimezone));
      // API says UTC ...
      c.unavailablePeriods.value = ServiceUnavailablePeriods(
        serviceId: 1,
        timezone: 'UTC',
        periods: const <UnavailablePeriod>[],
      );
      // ... but configured service timezone is authoritative.
      expect(c.schedulingTimezone, kServiceTimezone);
    });

    test('API unavailable timezone does not override configured service', () {
      final c = controllerFor(serviceIn(kServiceTimezone));
      c.unavailablePeriods.value = ServiceUnavailablePeriods(
        serviceId: 1,
        timezone: 'UTC',
        periods: const <UnavailablePeriod>[],
      );
      expect(c.schedulingTimezone, kServiceTimezone);
    });

    test('device timezone is never used as scheduling fallback', () {
      final c = controllerFor(serviceIn(kServiceTimezone));
      expect(c.schedulingTimezone, kServiceTimezone);
    });

    test('missing/blank/invalid configured timezone -> documented UTC fallback',
        () {
      expect(controllerFor(serviceIn('')).schedulingTimezone, 'UTC');
      expect(controllerFor(serviceIn('   ')).schedulingTimezone, 'UTC');
      expect(controllerFor(serviceIn('Not/AZone')).schedulingTimezone, 'UTC');
      expect(
        controllerFor(const CondoService(id: 1, name: 'x')).schedulingTimezone,
        'UTC',
      );
      expect(CondoServiceController.defaultSchedulingTimezone, 'UTC');
    });

    test('valid non-UTC configured timezone accepted', () {
      expect(controllerFor(serviceIn(kServiceTimezone)).schedulingTimezone,
          kServiceTimezone);
      expect(controllerFor(serviceIn('UTC')).schedulingTimezone, 'UTC');
      expect(controllerFor(serviceIn('GMT')).schedulingTimezone, 'GMT');
    });
  });

  group('ServiceScheduling.isSupportedTimezone', () {
    test('known/unknown', () {
      expect(ServiceScheduling.isSupportedTimezone(kServiceTimezone), isTrue);
      expect(ServiceScheduling.isSupportedTimezone('UTC'), isTrue);
      expect(ServiceScheduling.isSupportedTimezone('utc'), isTrue);
      expect(ServiceScheduling.isSupportedTimezone('GMT'), isTrue);
      expect(ServiceScheduling.isSupportedTimezone('  $kServiceTimezone  '),
          isTrue);
      expect(ServiceScheduling.isSupportedTimezone(''), isFalse);
      expect(ServiceScheduling.isSupportedTimezone('   '), isFalse);
      expect(ServiceScheduling.isSupportedTimezone('Not/AZone'), isFalse);
    });
  });

  group('unavailable-period parsing (absolute instants)', () {
    test('UTC offsets preserved; converted periods match Asia/Yangon', () {
      final parsed = ServiceUnavailablePeriods.fromJson(kDecember7ApiResponse);
      expect(parsed.timezone, 'UTC');
      expect(parsed.periods.length, 3);
      expect(parsed.periods[0].start, DateTime.utc(2026, 12, 4, 17, 30));
      expect(parsed.periods[0].end, DateTime.utc(2026, 12, 7, 1, 30));
      expect(parsed.periods[1].start, DateTime.utc(2026, 12, 7, 3, 30));
      expect(parsed.periods[1].end, DateTime.utc(2026, 12, 7, 6, 30));
      expect(parsed.periods[2].start, DateTime.utc(2026, 12, 7, 10, 30));
      expect(parsed.periods[2].end, DateTime.utc(2026, 12, 8, 2, 30));

      final yangon = tz.getLocation(kServiceTimezone);
      String my(DateTime d) => tz.TZDateTime.from(d, yangon).toString();
      // Converted periods (local wall time) per investigation section 2.
      expect(my(parsed.periods[0].end), contains('2026-12-07 08:00'));
      expect(my(parsed.periods[1].start), contains('2026-12-07 10:00'));
      expect(my(parsed.periods[1].end), contains('2026-12-07 13:00'));
      expect(my(parsed.periods[2].start), contains('2026-12-07 17:00'));
      expect(my(parsed.periods[2].end), contains('2026-12-08 09:00'));
    });
  });

  group('half-open boundaries', () {
    final period = <UnavailablePeriod>[
      UnavailablePeriod(
        start: DateTime.utc(2026, 12, 7, 10),
        end: DateTime.utc(2026, 12, 7, 11),
      ),
    ];

    test('slotEnd == periodStart -> no overlap', () {
      expect(
        ServiceScheduling.slotOverlapsUnavailable(
          DateTime.utc(2026, 12, 7, 9),
          DateTime.utc(2026, 12, 7, 10),
          period,
        ),
        isFalse,
      );
    });

    test('slotStart == periodEnd -> no overlap', () {
      expect(
        ServiceScheduling.slotOverlapsUnavailable(
          DateTime.utc(2026, 12, 7, 11),
          DateTime.utc(2026, 12, 7, 12),
          period,
        ),
        isFalse,
      );
    });

    test('1-minute interior overlap -> overlap', () {
      expect(
        ServiceScheduling.slotOverlapsUnavailable(
          DateTime.utc(2026, 12, 7, 9, 59),
          DateTime.utc(2026, 12, 7, 10, 1),
          period,
        ),
        isTrue,
      );
    });

    test('slot inside period -> overlap', () {
      expect(
        ServiceScheduling.slotOverlapsUnavailable(
          DateTime.utc(2026, 12, 7, 10, 30),
          DateTime.utc(2026, 12, 7, 10, 45),
          period,
        ),
        isTrue,
      );
    });
  });

  group('cross-midnight + partial-day', () {
    test('cross-midnight period ending at slot start does not block', () {
      final periods = <UnavailablePeriod>[
        UnavailablePeriod(
          start: DateTime.utc(2026, 12, 6, 22), // Dec 6 04:30 Myanmar prev day
          end: DateTime.utc(2026, 12, 7, 1, 30), // Dec 7 08:00 Myanmar
        ),
      ];
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: periods,
        timezone: kServiceTimezone,
        now: beforeDecember7,
      );
      // slot 08:00-09:00 Myanmar (=01:30Z-02:30Z) starts exactly at period
      // end (08:00 local == 01:30Z): half-open => not blocked.
      expect(slots.first.isAvailable, isTrue); // 08:00-09:00
      expect(ServiceScheduling.availableSlotCount(slots), 9);
    });

    test('cross-midnight period overlapping morning blocks correct slots', () {
      final periods = <UnavailablePeriod>[
        UnavailablePeriod(
          start: DateTime.utc(2026, 12, 6, 22), // cross-midnight into Dec 7
          end: DateTime.utc(2026, 12, 7, 3, 30), // Dec 7 10:00 Myanmar
        ),
      ];
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: periods,
        timezone: kServiceTimezone,
        now: beforeDecember7,
      );
      expect(slots[0].isAvailable, isFalse); // 08:00-09:00 blocked
      expect(slots[1].isAvailable, isFalse); // 09:00-10:00 blocked
      expect(slots[2].isAvailable, isTrue); // 10:00-11:00 boundary available
      expect(ServiceScheduling.availableSlotCount(slots), 7);
    });

    test('partial-day period blocks only overlapping slot(s)', () {
      final periods = <UnavailablePeriod>[
        UnavailablePeriod(
          start: DateTime.utc(2026, 12, 7, 4, 0), // 10:30 Myanmar
          end: DateTime.utc(2026, 12, 7, 4, 15), // 10:45 Myanmar
        ),
      ];
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: periods,
        timezone: kServiceTimezone,
        now: beforeDecember7,
      );
      expect(ServiceScheduling.availableSlotCount(slots), 8);
      expect(slots[2].isAvailable, isFalse); // 10:00-11:00
    });
  });

  group('device timezone independence', () {
    test('different tz.local yields identical availability', () {
      final periods = periodsFrom(kDecember7ApiResponse);
      List<bool> avail() => ServiceScheduling.slotsForDate(
            serviceIn(kServiceTimezone),
            DateTime(2026, 12, 7),
            unavailablePeriods: periods,
            timezone: kServiceTimezone,
            now: beforeDecember7,
          ).map((s) => s.isAvailable).toList();

      final original = tz.local;
      addTearDown(() => tz.setLocalLocation(original));

      tz.setLocalLocation(tz.UTC);
      final utcDevice = avail();
      tz.setLocalLocation(tz.getLocation('America/New_York'));
      final nyDevice = avail();
      tz.setLocalLocation(tz.getLocation(kServiceTimezone));
      final yangonDevice = avail();

      expect(utcDevice, nyDevice);
      expect(utcDevice, yangonDevice);
      expect(utcDevice.where((a) => a).length, 6);
    });
  });

  group('past-slot disabling (unchanged, independent of overlap)', () {
    test('slot at or before now is unavailable', () {
      final periods = const <UnavailablePeriod>[];
      // 08:00 Myanmar Dec 7 == 01:30Z Dec 7.
      final atSlotStart = DateTime.utc(2026, 12, 7, 1, 30);
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: periods,
        timezone: kServiceTimezone,
        now: atSlotStart,
      );
      expect(slots.first.isAvailable, isFalse); // slot started exactly now
      expect(slots[1].isAvailable, isTrue); // 09:00 still future
    });

    test('no overlap + future + not past => available', () {
      final slots = ServiceScheduling.slotsForDate(
        serviceIn(kServiceTimezone),
        DateTime(2026, 12, 7),
        unavailablePeriods: const <UnavailablePeriod>[],
        timezone: kServiceTimezone,
        now: beforeDecember7,
      );
      expect(ServiceScheduling.availableSlotCount(slots), 9);
    });
  });

  group('service timezone cache round-trip', () {
    test('toJson includes timezone; restoration keeps it (not reverted UTC)',
        () {
      const service = CondoService(
        id: 1,
        name: 'Deep clean',
        timezone: kServiceTimezone,
      );
      final json = service.toJson();
      expect(json['timezone'], kServiceTimezone);

      final restored = CondoService.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(restored.timezone, kServiceTimezone);
      expect(restored.timezone, isNot('UTC'));
    });
  });
}

class _FakeRepo extends Fake implements CondoServiceRepository {}
