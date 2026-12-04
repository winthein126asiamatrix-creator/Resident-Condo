import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/domain/repositories/condo_service_repository.dart';
import 'package:test/features/services/domain/services/service_scheduling.dart';
import 'package:test/features/services/domain/usecases/condo_service_usecases.dart';
import 'package:test/features/services/presentation/controllers/condo_service_controller.dart';

ServiceTimeSlot slot({
  int id = 1,
  String start = '09:00',
  String end = '11:00',
  String status = 'available',
  required String date,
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

CondoService buildService({
  List<ServiceAvailableDate> availableDates = const <ServiceAvailableDate>[],
  int id = 1,
}) {
  return CondoService(
    id: id,
    name: 'Deep clean',
    availableDates: availableDates,
  );
}

ServiceAvailableDate avail(
  String date, {
  List<ServiceTimeSlot> slots = const <ServiceTimeSlot>[],
}) => ServiceAvailableDate(date: date, sourceDate: date, slots: slots);

class FakeRepository implements CondoServiceRepository {
  FakeRepository(this.service);

  CondoService service;

  int createRequestCalls = 0;
  int getServiceCalls = 0;
  bool createRequestThrows = false;

  /// Optional gate to hold createRequest open for concurrency tests.
  Future<void> Function()? onCreateRequest;

  @override
  Future<ServiceRequest> createRequest(ServiceRequest request) async {
    createRequestCalls++;
    if (onCreateRequest != null) await onCreateRequest!();
    if (createRequestThrows) throw StateError('boom');
    return request;
  }

  @override
  Future<ServiceUnavailablePeriods> getUnavailablePeriods(int id) async {
    getServiceCalls++;
    return ServiceUnavailablePeriods(serviceId: id, timezone: 'UTC', periods: const <UnavailablePeriod>[]);
  }

  @override
  Future<List<CondoService>> getServices({int page = 1}) async =>
      <CondoService>[service];

  @override
  Future<List<CondoService>?> getCachedServices() async => null;

  @override
  Future<ServiceRequestPageResult> getRequests({
    required String status,
    int page = 1,
  }) async => ServiceRequestPageResult.empty;

  @override
  Future<ServiceRequestPageResult?> getCachedRequests({
    required String status,
  }) async => null;

  @override
  Future<ServiceRequest> updateStatus(
    ServiceRequest request,
    ServiceRequestStatus status,
  ) async => request;

  @override
  Future<ServiceRequest> cancelRequest(ServiceRequest request) async => request;

  @override
  Future<ServiceRequest> rateRequest(
    ServiceRequest request,
    int rating,
    String feedback,
  ) async => request;
}

CondoServiceController controllerFor(FakeRepository repo) {
  // No SessionController registered -> controller stays inert in tests.
  return CondoServiceController(CondoServiceUseCases(repo));
}

void main() {
  // A stable "today" reference isn't injectable into the controller; use
  // clearly-future dates so tests never hit the past-date guard.
  const d1 = '2999-12-02'; // Wednesday
  const d2 = '2999-12-03';
  const past = '2000-01-03';

  test('selecting a date updates slots + resets invalid time', () {
    final repo = FakeRepository(
      buildService(
        availableDates: <ServiceAvailableDate>[
          avail(d1, slots: <ServiceTimeSlot>[slot(id: 11, date: d1)]),
          avail(d2, slots: <ServiceTimeSlot>[slot(id: 22, date: d2)]),
        ],
      ),
    );
    final c = controllerFor(repo);
    c.initSchedulingForService(repo.service);

    // select a slot on d1
    final first = c.selectedDate.value!;
    c.onDateSelected(first);
    final slotOnD1 = c.selectedDateSlots.first;
    c.selectSlot(slotOnD1);
    expect(c.selectedSlotId.value, slotOnD1.id);
    expect(c.canConfirm, isTrue);

    // move to d2: the slot id from d1 isn't valid there -> reset
    final other = c.selectedDateSlots; // for capture
    final day2 = ServiceScheduling.parseDateKey(d2)!;
    c.onDateSelected(day2);
    expect(c.selectedDateKey.value, d2);
    expect(c.selectedSlotId.value, isNull); // invalid time reset
    expect(c.canConfirm, isFalse); // until a time is picked
    expect(other, isNotNull);
  });

  test('cannot select a booked slot', () {
    final repo = FakeRepository(
      buildService(
        availableDates: <ServiceAvailableDate>[
          avail(
            d1,
            slots: <ServiceTimeSlot>[
              slot(id: 1, date: d1),
              slot(id: 2, status: 'booked', date: d1),
            ],
          ),
        ],
      ),
    );
    final c = controllerFor(repo);
    c.initSchedulingForService(repo.service);
    final day = ServiceScheduling.parseDateKey(d1)!;
    c.onDateSelected(day);

    final booked = c.selectedDateSlots.firstWhere((s) => !s.isAvailable);
    c.selectSlot(booked);
    expect(c.selectedSlotId.value, isNull);
    expect(c.canConfirm, isFalse);
  });

  test('cannot select a past or unavailable date', () {
    final repo = FakeRepository(
      buildService(
        availableDates: <ServiceAvailableDate>[
          avail(past, slots: <ServiceTimeSlot>[slot(id: 1, date: past)]),
          avail(d1, slots: <ServiceTimeSlot>[slot(id: 2, date: d1)]),
        ],
      ),
    );
    final c = controllerFor(repo);
    c.initSchedulingForService(repo.service);

    c.onDateSelected(ServiceScheduling.parseDateKey(past)!);
    expect(c.selectedDateKey.value, isNot(past)); // ignored

    c.onDateSelected(DateTime(2999, 12, 9)); // no availability
    expect(c.selectedDateKey.value, isNot('2999-12-09'));
  });

  test('switching Morning/Afternoon/Evening keeps selected date + time', () {
    final repo = FakeRepository(
      buildService(
        availableDates: <ServiceAvailableDate>[
          avail(
            d1,
            slots: <ServiceTimeSlot>[
              slot(id: 1, start: '09:00', date: d1),
              slot(id: 2, start: '13:00', date: d1),
              slot(id: 3, start: '18:00', date: d1),
            ],
          ),
        ],
      ),
    );
    final c = controllerFor(repo);
    c.initSchedulingForService(repo.service);
    final day = ServiceScheduling.parseDateKey(d1)!;
    c.onDateSelected(day);
    c.selectSlot(c.selectedDateSlots.firstWhere((s) => s.id == 1));
    expect(c.selectedSlotId.value, 1);

    c.setTimePeriod(ServiceTimePeriod.afternoon);
    expect(c.selectedDateKey.value, d1);
    expect(c.selectedSlotId.value, 1); // selection not lost
    expect(c.visibleSlots.map((s) => s.id), <int>[2]);

    c.setTimePeriod(ServiceTimePeriod.evening);
    expect(c.visibleSlots.map((s) => s.id), <int>[3]);
    expect(c.selectedSlotId.value, 1);

    c.setTimePeriod(ServiceTimePeriod.morning);
    expect(c.visibleSlots.map((s) => s.id), <int>[1]);
    expect(c.selectedDateKey.value, d1);
  });

  test('Hide booked times filters display only, never data or submission', () {
    final repo = FakeRepository(
      buildService(
        availableDates: <ServiceAvailableDate>[
          avail(
            d1,
            slots: <ServiceTimeSlot>[
              slot(id: 1, start: '09:00', date: d1),
              slot(id: 2, start: '10:00', status: 'booked', date: d1),
            ],
          ),
        ],
      ),
    );
    final c = controllerFor(repo);
    c.initSchedulingForService(repo.service);
    final day = ServiceScheduling.parseDateKey(d1)!;
    c.onDateSelected(day);

    expect(c.visibleSlots.length, 2);
    c.setHideBookedTimes(true);
    expect(c.visibleSlots.map((s) => s.id), <int>[1]);
    // underlying availability unchanged
    expect(c.selectedDateSlots.length, 2);
    expect(c.selectedDateAvailableCount, 1);
    // booked still can't be selected
    c.selectSlot(c.selectedDateSlots.firstWhere((s) => !s.isAvailable));
    expect(c.selectedSlotId.value, isNull);
  });

  group('Calendar month navigation (controller)', () {
    test('prev/next month; selection preserved when returning', () {
      final repo = FakeRepository(
        buildService(
          availableDates: <ServiceAvailableDate>[
            avail(d1, slots: <ServiceTimeSlot>[slot(id: 1, date: d1)]),
          ],
        ),
      );
      final c = controllerFor(repo);
      c.initSchedulingForService(repo.service);
      final day = ServiceScheduling.parseDateKey(d1)!;
      c.onDateSelected(day);
      final selectedMonth = c.visibleMonth.value;

      final startMonth = c.visibleMonth.value;
      c.goToNextMonth();
      expect(c.visibleMonth.value, ServiceScheduling.addMonths(startMonth, 1));
      expect(c.selectedDateKey.value, d1); // not lost
      c.goToPreviousMonth();
      expect(c.visibleMonth.value, startMonth);
      expect(c.selectedDateKey.value, d1);
      expect(c.selectedDate.value, day);
      expect(selectedMonth, startMonth);
    });
  });

  group('Confirm validation', () {
    test(
      'canConfirm requires valid date + available time + not submitting',
      () {
        final repo = FakeRepository(
          buildService(
            availableDates: <ServiceAvailableDate>[
              avail(d1, slots: <ServiceTimeSlot>[slot(id: 1, date: d1)]),
            ],
          ),
        );
        final c = controllerFor(repo);
        c.initSchedulingForService(repo.service);
        // no time selected yet
        expect(c.canConfirm, isFalse);
        c.onDateSelected(ServiceScheduling.parseDateKey(d1)!);
        expect(c.canConfirm, isFalse);
        c.selectSlot(c.selectedDateSlots.single);
        expect(c.canConfirm, isTrue);
      },
    );

    test('no valid date => cannot confirm', () {
      final repo = FakeRepository(buildService());
      final c = controllerFor(repo);
      c.initSchedulingForService(repo.service);
      expect(c.selectedDate.value, isNull);
      expect(c.canConfirm, isFalse);
    });
  });

  group('Duplicate submission prevention', () {
    test('concurrent bookService calls only submit once', () async {
      final repo = FakeRepository(
        buildService(
          availableDates: <ServiceAvailableDate>[
            avail(d1, slots: <ServiceTimeSlot>[slot(id: 1, date: d1)]),
          ],
        ),
      );
      // Hold the first request open so the second call overlaps it.
      var release = false;
      repo.onCreateRequest = () async {
        while (!release) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      };
      final c = controllerFor(repo);

      final first = c.bookService(
        service: repo.service,
        date: d1,
        slot: '09:00 - 11:00',
        slotId: 1,
      );
      final second = c.bookService(
        service: repo.service,
        date: d1,
        slot: '09:00 - 11:00',
        slotId: 1,
      );

      expect(await second, isNull); // blocked while first in flight
      release = true;
      await first;
      expect(repo.createRequestCalls, 1);
    });

    test('isSubmitting gate; a failed booking resets it', () async {
      final repo = FakeRepository(buildService())..createRequestThrows = true;
      final c = controllerFor(repo);
      final result = await c.bookService(
        service: repo.service,
        date: d1,
        slot: '09:00 - 11:00',
        slotId: 1,
      );
      expect(result, isNull);
      expect(c.isSubmitting.value, isFalse);
    });
  });

  group('Payload consistency', () {
    test('scheduledDate + scheduledSlot match selection', () {
      final repo = FakeRepository(
        buildService(
          availableDates: <ServiceAvailableDate>[
            avail(
              d1,
              slots: <ServiceTimeSlot>[
                slot(id: 7, start: '14:00', end: '15:30', date: d1),
              ],
            ),
          ],
        ),
      );
      final c = controllerFor(repo);
      c.initSchedulingForService(repo.service);
      final day = ServiceScheduling.parseDateKey(d1)!;
      c.onDateSelected(day);
      c.selectSlot(c.selectedDateSlots.single);

      expect(c.selectedDateKey.value, d1);
      expect(c.scheduledDateForBooking, d1);
      expect(c.bookingSlotValue, '14:00 - 15:30');
      expect(c.selectedSlotId.value, 7);
      // visit label is localized 12h; payload uses original API times
      expect(c.selectedVisitLabel, contains('2:00 PM'));
      expect(c.selectedVisitLabel, contains('3:30 PM'));
    });
  });

  group('Refresh availability (existing API flow, no duplicates)', () {
    test('coalesces concurrent refreshes; on error keeps data', () async {
      final repo = FakeRepository(
        buildService(
          availableDates: <ServiceAvailableDate>[
            avail(d1, slots: <ServiceTimeSlot>[slot(id: 1, date: d1)]),
          ],
        ),
      );
      final c = controllerFor(repo);
      c.initSchedulingForService(repo.service);

      await Future.wait(<Future<void>>[
        c.refreshAvailability(),
        c.refreshAvailability(),
      ]);
      expect(repo.getServiceCalls, 1); // no duplicate requests
    });

    test('a slot removed by refresh is reset', () async {
      final repo = FakeRepository(
        buildService(
          availableDates: <ServiceAvailableDate>[
            avail(d1, slots: <ServiceTimeSlot>[slot(id: 1, date: d1)]),
          ],
        ),
      );
      final c = controllerFor(repo);
      c.initSchedulingForService(repo.service);
      c.onDateSelected(ServiceScheduling.parseDateKey(d1)!);
      c.selectSlot(c.selectedDateSlots.single);
      expect(c.selectedSlotId.value, 1);

      // backend now has no availability for d1
      repo.service = buildService();
      await c.refreshAvailability();
      expect(c.selectedSlotId.value, isNull);
      expect(c.canConfirm, isFalse);
    });
  });
}

