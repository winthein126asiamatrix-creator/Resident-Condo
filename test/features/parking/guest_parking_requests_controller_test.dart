import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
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

GuestParkingRequestsResponse page({
  required List<int> ids,
  required int pageNumber,
  required int total,
}) {
  return GuestParkingRequestsResponse(
    items: [
      for (final id in ids)
        GuestParkingRequestSummary.fromJson(guestRequestJson(id: id)),
    ],
    page: pageNumber,
    limit: 20,
    total: total,
  );
}

void main() {
  test('loads the first page', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = page(ids: [21], pageNumber: 1, total: 1);
    final controller = buildController(remote);

    await controller.loadGuestParkingRequests();

    expect(controller.guestParkingRequests.length, 1);
    expect(controller.guestParkingRequestsTotal.value, 1);
    expect(controller.guestParkingRequestsPage.value, 1);
    expect(controller.guestParkingRequestsError.value, isNull);
    expect(remote.listRequests.single, (page: 1, limit: 20));
  });

  test('an empty page is a success', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = GuestParkingRequestsResponse(
        items: const [],
        page: 1,
        limit: 20,
        total: 0,
      );
    final controller = buildController(remote);

    await controller.loadGuestParkingRequests();

    expect(controller.guestParkingRequests, isEmpty);
    expect(controller.guestParkingRequestsTotal.value, 0);
    expect(controller.guestParkingRequestsError.value, isNull);
  });

  test('a list error keeps the previously loaded items', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = page(ids: [21], pageNumber: 1, total: 1);
    final controller = buildController(remote);
    await controller.loadGuestParkingRequests();

    remote.listError = const ApiException(
      'The server had a problem. Please try again shortly.',
      kind: ApiFailureKind.server,
      statusCode: 500,
    );
    await controller.loadGuestParkingRequests();

    expect(controller.guestParkingRequests.length, 1);
    expect(
      controller.guestParkingRequestsError.value,
      'The server had a problem. Please try again shortly.',
    );
  });

  test('pagination appends pages without duplicates', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = page(ids: [1, 2], pageNumber: 1, total: 3);
    final controller = buildController(remote);
    await controller.loadGuestParkingRequests();
    expect(controller.hasMoreGuestParkingRequests, isTrue);

    // The second page repeats id 2 and adds id 3.
    remote.listResponse = page(ids: [2, 3], pageNumber: 2, total: 3);
    await controller.loadMoreGuestParkingRequests();

    expect(controller.guestParkingRequests.map((item) => item.id), [1, 2, 3]);
    expect(controller.guestParkingRequestsPage.value, 2);
    expect(controller.hasMoreGuestParkingRequests, isFalse);
  });

  test('duplicate pagination requests are prevented', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listResponse = page(ids: [1], pageNumber: 1, total: 5);
    final controller = buildController(remote);
    await controller.loadGuestParkingRequests();

    remote.listPending = Completer<GuestParkingRequestsResponse>();
    final first = controller.loadMoreGuestParkingRequests();
    final second = controller.loadMoreGuestParkingRequests();
    await pumpEventQueue();

    expect(remote.listCalls, 2); // one initial + one "more"

    remote.listPending!.complete(page(ids: [2], pageNumber: 2, total: 5));
    await first;
    await second;
    expect(controller.guestParkingRequests.length, 2);
  });

  test('loads details once and reuses them', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    await controller.loadGuestParkingRequestDetails(21);
    expect(controller.guestParkingRequestDetails.value?.id, 21);
    expect(remote.detailCalls, 1);

    await controller.loadGuestParkingRequestDetails(21);
    expect(remote.detailCalls, 1);

    await controller.loadGuestParkingRequestDetails(21, force: true);
    expect(remote.detailCalls, 2);
  });

  test('a details failure surfaces an error, not a request', () async {
    final remote = FakeParkingRemoteDataSource()
      ..detailsError = const ApiException(
        'Request not found.',
        kind: ApiFailureKind.notFound,
        statusCode: 404,
      );
    final controller = buildController(remote);

    await controller.loadGuestParkingRequestDetails(99);

    expect(controller.guestParkingRequestDetails.value, isNull);
    expect(
      controller.guestParkingRequestDetailsError.value,
      'Request not found.',
    );
  });

  test('clear drops all account-scoped guest state', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    await controller.loadGuestParkingRequests();
    await controller.loadGuestParkingRequestDetails(21);

    controller.clear();

    expect(controller.guestParkingRequests, isEmpty);
    expect(controller.guestParkingRequestsTotal.value, 0);
    expect(controller.guestParkingRequestDetails.value, isNull);
    expect(controller.guestParkingRequestsError.value, isNull);
    expect(controller.guestParkingRequestDetailsError.value, isNull);
  });
}
