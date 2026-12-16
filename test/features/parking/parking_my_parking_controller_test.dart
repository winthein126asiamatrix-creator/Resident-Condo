import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';

import 'support/parking_test_support.dart';

ParkingController buildController(FakeParkingRemoteDataSource remote) {
  return ParkingController(
    ParkingUseCases(
      ParkingRepositoryImpl(
        ParkingLocalDataSource(
          guestParkingReservations: const [],
          slotRequests: const [],
        ),
        remote,
      ),
    ),
  );
}

void main() {
  test('loads the allocations and max visit hours', () async {
    final controller = buildController(FakeParkingRemoteDataSource());

    await controller.loadMyParking();

    expect(controller.myParking.value?.unitId, 12);
    expect(controller.assignedParkingCount, 2);
    expect(controller.maxVisitHours, 72);
    expect(controller.myParkingError.value, isNull);
    expect(controller.isMyParkingLoading.value, isFalse);
  });

  test('an empty allocation list is a success, not an error', () async {
    final controller = buildController(
      FakeParkingRemoteDataSource(response: emptyMyParking()),
    );

    await controller.loadMyParking();

    expect(controller.myParking.value, isNotNull);
    expect(controller.myParking.value!.allocations, isEmpty);
    expect(controller.assignedParkingCount, 0);
    expect(controller.myParkingError.value, isNull);
  });

  test('an API error keeps the previously loaded data', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    await controller.loadMyParking();

    remote.error = const ApiException(
      'The server had a problem. Please try again shortly.',
      kind: ApiFailureKind.server,
      statusCode: 500,
    );
    await controller.loadMyParking(force: true);

    expect(controller.myParking.value?.allocations.length, 2);
    expect(
      controller.myParkingError.value,
      'The server had a problem. Please try again shortly.',
    );
  });

  test('reuses an in-flight request', () async {
    final remote = FakeParkingRemoteDataSource()
      ..pending = Completer<MyParkingResponse>();
    final controller = buildController(remote);

    final first = controller.loadMyParking();
    final second = controller.loadMyParking();
    await pumpEventQueue();

    expect(remote.calls, 1);

    remote.pending!.complete(sampleMyParking());
    await first;
    await second;

    expect(controller.myParking.value?.allocations.length, 2);
  });

  test('a forced refresh calls the API again', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    await controller.loadMyParking();
    await controller.loadMyParking(force: true);

    expect(remote.calls, 2);
  });

  test('a response for another account is not adopted', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    final future = controller.loadMyParking();
    // Sign-out / account switch invalidates the request while it is running.
    controller.clear();
    await future;

    expect(controller.myParking.value, isNull);
  });
}
