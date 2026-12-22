import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/models/visitor_parking_slot.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/services/app_data_invalidation.dart';
import 'package:test/features/visitors/data/repositories/parking_visitor_repository_impl.dart';
import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_registration.dart';
import 'package:test/features/visitors/domain/usecases/parking_visitor_usecases.dart';
import 'package:test/features/visitors/presentation/controllers/parking_visitor_controller.dart';

import '../parking/support/parking_test_support.dart';

ParkingVisitorController buildController(
  FakeParkingRemoteDataSource remote, {
  Set<String> slotConflictCodes = const <String>{},
}) {
  return ParkingVisitorController(
    ParkingVisitorUseCases(ParkingVisitorRepositoryImpl(remote)),
    slotConflictCodes: slotConflictCodes,
  );
}

VisitorRegistrationRequest buildRegistration({
  String name = 'Aung Aung',
  bool hasVehicle = false,
  int? slotId,
}) {
  return VisitorRegistrationRequest(
    name: name,
    visitFrom: DateTime.utc(2026, 12, 18, 9),
    visitTo: DateTime.utc(2026, 12, 18, 12),
    hasVehicle: hasVehicle,
    plateNumber: hasVehicle ? 'YGN-1234' : null,
    slotId: slotId,
  );
}

AvailableSlotsResponse slotsPage({
  required List<int> ids,
  int page = 1,
  int? total,
}) {
  return AvailableSlotsResponse(
    items: [
      for (final id in ids) ParkingSlot(id: id, code: 'P-$id'),
    ],
    page: page,
    limit: 20,
    total: total ?? ids.length,
  );
}

VisitorSummary summary({
  required int id,
  String name = 'Aung Aung',
  String state = 'submitted',
  DateTime? visitFrom,
}) {
  return VisitorSummary(
    id: id,
    name: name,
    stateValue: state,
    visitFrom: visitFrom,
  );
}

void main() {
  test('loads the first page and exposes summary counts', () async {
    final remote = FakeParkingRemoteDataSource()
      ..visitorsListResponse = VisitorListResponse(
        items: [
          summary(
            id: 7,
            visitFrom: DateTime.now().toUtc().add(const Duration(days: 1)),
          ),
          summary(
            id: 8,
            name: 'Su Su',
            state: 'cancelled',
            visitFrom: DateTime.now().toUtc().add(const Duration(days: 1)),
          ),
        ],
        page: 1,
        limit: 20,
        total: 3,
      );
    final controller = buildController(remote);

    await controller.loadVisitors();

    expect(controller.visitors.length, 2);
    expect(controller.totalVisitors, 3);
    // Only the submitted future visit counts; cancelled never does.
    expect(controller.upcomingVisits, 1);
    expect(controller.hasMoreVisitors, isTrue);
    expect(controller.visitorsError.value, isNull);
  });

  test('loads the next page without duplicating records', () async {
    final remote = FakeParkingRemoteDataSource()
      ..visitorsListResponse = VisitorListResponse(
        items: [summary(id: 7), summary(id: 8, name: 'Su Su')],
        page: 1,
        limit: 20,
        total: 3,
      );
    final controller = buildController(remote);
    await controller.loadVisitors();

    remote.visitorsListResponse = VisitorListResponse(
      items: [
        summary(id: 8, name: 'Su Su'),
        summary(id: 9, name: 'Kyaw Kyaw'),
      ],
      page: 2,
      limit: 20,
      total: 3,
    );
    await controller.loadMoreVisitors();

    expect(controller.visitors.map((item) => item.id), [7, 8, 9]);
    expect(controller.hasMoreVisitors, isFalse);
  });

  test('registers a visitor with the idempotency key and refreshes', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    final response = await controller.registerVisitor(
      buildRegistration(),
      idempotencyKey: 'key-1',
    );

    expect(response, isNotNull);
    expect(remote.registrationCalls, 1);
    expect(remote.idempotencyKeys, ['key-1']);
    expect(controller.lastVisitorRegistration.value, same(response));
    expect(remote.visitorsListCalls, 1);
    expect(controller.visitorRegistrationError.value, isNull);
  });

  test('rejects an invalid registration without calling the API', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    final response = await controller.registerVisitor(
      buildRegistration(name: '  '),
    );

    expect(response, isNull);
    expect(controller.visitorRegistrationError.value, 'Visitor name is required.');
    expect(remote.registrationCalls, 0);
  });

  test('maps registration API failures to a resident message', () async {
    final remote = FakeParkingRemoteDataSource()
      ..registrationError = const ApiException(
        'You have overdue invoices.',
        kind: ApiFailureKind.server,
        statusCode: 409,
      );
    final controller = buildController(remote);

    final response = await controller.registerVisitor(buildRegistration());

    expect(response, isNull);
    expect(
      controller.visitorRegistrationError.value,
      'You have overdue invoices.',
    );
  });

  test('cancels by Visitor ID and refreshes the detail', () async {
    final remote = FakeParkingRemoteDataSource()
      ..visitorDetailResponse = const VisitorDetail(
        id: 7,
        name: 'Aung Aung',
        stateValue: 'submitted',
        canCancel: true,
      );
    final controller = buildController(remote);
    await controller.loadVisitorDetails(7);

    final cancelled = await controller.cancelVisitor(7);

    expect(cancelled, isNotNull);
    expect(remote.cancelledVisitorIds, [7]);
    expect(remote.visitorDetailCalls, 2);
  });

  test('a NOT_CANCELLABLE code gets dedicated feedback and refreshes', () async {
    final remote = FakeParkingRemoteDataSource()
      ..visitorCancelError = const ApiException(
        'Already checked in.',
        kind: ApiFailureKind.server,
        statusCode: 409,
        code: 'NOT_CANCELLABLE',
      );
    final controller = buildController(remote);

    final cancelled = await controller.cancelVisitor(7);

    expect(cancelled, isNull);
    expect(
      controller.visitorCancelError.value,
      'This visitor can no longer be cancelled.',
    );
    expect(remote.visitorsListCalls, 1);
    expect(remote.visitorDetailCalls, 1);
  });

  test('parking invalidation refreshes visitor data', () async {
    addTearDown(Get.reset);
    final invalidation = AppDataInvalidation();
    Get.put<AppDataInvalidation>(invalidation);
    final remote = FakeParkingRemoteDataSource()
      ..visitorsListResponse = VisitorListResponse(
        items: [summary(id: 7)],
        page: 1,
        limit: 20,
        total: 1,
      );
    final controller = buildController(remote);
    controller.onInit();
    addTearDown(controller.onClose);
    await controller.loadVisitors();
    final before = remote.visitorsListCalls;

    invalidation.invalidateParking();
    await pumpEventQueue();

    expect(remote.visitorsListCalls, greaterThan(before));
  });

  test('clear drops the previous account visitor state', () async {
    final remote = FakeParkingRemoteDataSource()
      ..visitorsListResponse = VisitorListResponse(
        items: [summary(id: 7)],
        page: 1,
        limit: 20,
        total: 1,
      );
    final controller = buildController(remote);
    await controller.loadVisitors();
    await controller.registerVisitor(buildRegistration());

    controller.clear();

    expect(controller.visitors, isEmpty);
    expect(controller.totalVisitors, 0);
    expect(controller.lastVisitorRegistration.value, isNull);
    expect(controller.visitorRegistrationError.value, isNull);
  });

  group('available slots', () {
    final query = SlotQuery.forDates(
      visitFrom: DateTime.utc(2026, 12, 18, 9),
      visitTo: DateTime.utc(2026, 12, 18, 12),
    );

    test('loads slots for the exact visit range', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9, 10]);
      final controller = buildController(remote);

      await controller.loadAvailableSlots(query);

      expect(remote.slotQueries.single, query);
      expect(controller.availableSlots.map((slot) => slot.id), [9, 10]);
      expect(controller.availableSlotsTotal.value, 2);
      expect(controller.isAvailableSlotsLoading.value, isFalse);
    });

    test('a new query clears the selection', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9]);
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);
      controller.selectSlot(9);
      expect(controller.hasSelectedSlot, isTrue);

      final other = SlotQuery.forDates(
        visitFrom: DateTime.utc(2026, 12, 19, 9),
        visitTo: DateTime.utc(2026, 12, 19, 12),
      );
      await controller.loadAvailableSlots(other);

      expect(controller.selectedSlotId.value, isNull);
    });

    test('a refresh drops a selection that is no longer listed', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9]);
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);
      controller.selectSlot(9);
      expect(controller.hasSelectedSlot, isTrue);

      remote.availableSlotsResponse = slotsPage(ids: [10]);
      await controller.loadAvailableSlots(query, force: true);

      expect(controller.availableSlots.map((slot) => slot.id), [10]);
      expect(controller.selectedSlotId.value, isNull);
    });

    test('selectSlot ignores an id that is not listed', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9]);
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);

      controller.selectSlot(99);

      expect(controller.selectedSlotId.value, isNull);
    });

    test('loadMore appends the next page without duplicates', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9], total: 2);
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);
      expect(controller.hasMoreAvailableSlots, isTrue);

      remote.availableSlotsResponse = slotsPage(
        ids: [9, 10],
        page: 2,
        total: 2,
      );
      await controller.loadMoreAvailableSlots();

      expect(controller.availableSlots.map((slot) => slot.id), [9, 10]);
      expect(controller.hasMoreAvailableSlots, isFalse);
    });

    test('a verified slot conflict clears the selection and refreshes',
        () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9])
        ..registrationError = const ApiException(
          'The slot is taken.',
          kind: ApiFailureKind.server,
          statusCode: 409,
          code: 'SLOT_TAKEN',
        );
      final controller = buildController(
        remote,
        slotConflictCodes: const {'SLOT_TAKEN'},
      );
      await controller.loadAvailableSlots(query);
      controller.selectSlot(9);

      final response = await controller.registerVisitor(
        buildRegistration(hasVehicle: true, slotId: 9),
      );

      expect(response, isNull);
      expect(controller.selectedSlotId.value, isNull);
      // The conflict triggered one availability refresh.
      expect(remote.slotQueries.length, 2);
    });

    test('an unverified 422 keeps the selection and its message', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9])
        ..registrationError = const ApiException(
          'Visit duration is too long.',
          kind: ApiFailureKind.validation,
          statusCode: 422,
        );
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);
      controller.selectSlot(9);

      final response = await controller.registerVisitor(
        buildRegistration(hasVehicle: true, slotId: 9),
      );

      expect(response, isNull);
      expect(controller.selectedSlotId.value, 9);
      expect(
        controller.visitorRegistrationError.value,
        'Visit duration is too long.',
      );
      expect(remote.slotQueries.length, 1);
    });

    test('clear drops the slot list and selection', () async {
      final remote = FakeParkingRemoteDataSource()
        ..availableSlotsResponse = slotsPage(ids: [9]);
      final controller = buildController(remote);
      await controller.loadAvailableSlots(query);
      controller.selectSlot(9);

      controller.clear();

      expect(controller.availableSlots, isEmpty);
      expect(controller.availableSlotsTotal.value, 0);
      expect(controller.selectedSlotId.value, isNull);
    });
  });
}
