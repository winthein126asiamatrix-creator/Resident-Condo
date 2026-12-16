import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/errors/app_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';

import 'support/parking_test_support.dart';

ParkingLocalDataSource buildDataSource({
  DateTime? now,
  List<ParkingSlotRequest>? slotRequests,
}) {
  return ParkingLocalDataSource(
    slotRequests: slotRequests ?? const [],
    guestParkingReservations: const [],
    now: () => now ?? DateTime(2026, 9, 25, 10, 0),
  );
}

ParkingSlotRequest request({
  int requestedSlots = 1,
  DateTime? preferredStartDate,
  ParkingSlotRequestStatus status = ParkingSlotRequestStatus.pending,
}) {
  return ParkingSlotRequest(
    id: '',
    requestedSlots: requestedSlots,
    requestDate: DateTime(2026, 9, 25),
    preferredStartDate: preferredStartDate ?? DateTime(2026, 10, 1),
    reason: '',
    parkingType: ParkingType.assigned,
    status: status,
  );
}

void main() {
  test('submitting creates exactly one pending request', () async {
    final dataSource = buildDataSource();
    final created = await dataSource.submitSlotRequest(request());

    expect(created.status, ParkingSlotRequestStatus.pending);
    expect(created.id, 'PSR-001');
    expect((await dataSource.getSlotRequests()).length, 1);
  });

  test('invalid requests are rejected and add nothing', () async {
    final dataSource = buildDataSource();
    expect(
      () => dataSource.submitSlotRequest(request(requestedSlots: 0)),
      throwsA(isA<AppException>()),
    );
    expect(
      () => dataSource.submitSlotRequest(
        request(preferredStartDate: DateTime(2026, 9, 1)),
      ),
      throwsA(isA<AppException>()),
    );
    expect(await dataSource.getSlotRequests(), isEmpty);
  });

  test('submitting does not change the assigned parking spaces', () async {
    final dataSource = buildDataSource();
    final before = (await dataSource.getSpaces())
        .where((space) => space.type == ParkingSpaceType.allocated)
        .length;
    await dataSource.submitSlotRequest(request(requestedSlots: 2));
    final after = (await dataSource.getSpaces())
        .where((space) => space.type == ParkingSpaceType.allocated)
        .length;
    expect(after, before);
  });

  test(
    'approved requests add to entitlement, pending and rejected do not',
    () async {
      final dataSource = buildDataSource(
        slotRequests: [
          request(requestedSlots: 2, status: ParkingSlotRequestStatus.approved),
          request(requestedSlots: 1, status: ParkingSlotRequestStatus.pending),
          request(requestedSlots: 3, status: ParkingSlotRequestStatus.rejected),
        ],
      );
      final controller = ParkingController(
        ParkingUseCases(
          ParkingRepositoryImpl(dataSource, FakeParkingRemoteDataSource()),
        ),
      );
      await controller.loadParking();

      expect(controller.approvedExtraSlots, 2);
    },
  );

  test('duplicate submissions are ignored while one is in flight', () async {
    final controller = ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(buildDataSource(), FakeParkingRemoteDataSource()),
      ),
    );

    final first = controller.submitSlotRequest(
      requestedSlots: 1,
      preferredStartDate: DateTime(2030, 1, 1),
    );
    final second = controller.submitSlotRequest(
      requestedSlots: 1,
      preferredStartDate: DateTime(2030, 1, 1),
    );
    final results = await Future.wait([first, second]);

    expect(results.first, isNotNull);
    expect(results.last, isNull);
    expect(controller.slotRequests.length, 1);
  });

  test('recent slot requests are latest first and capped at three', () {
    final controller = ParkingController(
      ParkingUseCases(
        ParkingRepositoryImpl(buildDataSource(), FakeParkingRemoteDataSource()),
      ),
    );
    controller.slotRequests.assignAll([
      ParkingSlotRequest(
        id: 'PSR-001',
        requestedSlots: 1,
        requestDate: DateTime(2026, 9, 1),
        preferredStartDate: DateTime(2026, 10, 1),
        reason: '',
        status: ParkingSlotRequestStatus.pending,
        parkingType: ParkingType.assigned,
      ),
      ParkingSlotRequest(
        id: 'PSR-002',
        requestedSlots: 1,
        requestDate: DateTime(2026, 9, 4),
        preferredStartDate: DateTime(2026, 10, 1),
        reason: '',
        status: ParkingSlotRequestStatus.pending,
        parkingType: ParkingType.assigned,
      ),
      ParkingSlotRequest(
        id: 'PSR-003',
        requestedSlots: 1,
        requestDate: DateTime(2026, 9, 2),
        preferredStartDate: DateTime(2026, 10, 1),
        reason: '',
        status: ParkingSlotRequestStatus.pending,
        parkingType: ParkingType.assigned,
      ),
      ParkingSlotRequest(
        id: 'PSR-004',
        requestedSlots: 1,
        requestDate: DateTime(2026, 9, 3),
        preferredStartDate: DateTime(2026, 10, 1),
        reason: '',
        status: ParkingSlotRequestStatus.pending,
        parkingType: ParkingType.assigned,
      ),
    ]);

    final recent = controller.recentSlotRequests;

    expect(recent.length, 3);
    expect(recent.map((item) => item.id), ['PSR-002', 'PSR-004', 'PSR-003']);
  });
}
