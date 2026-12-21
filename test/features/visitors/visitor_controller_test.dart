import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/visitors/data/repositories/parking_visitor_repository_impl.dart';
import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_registration.dart';
import 'package:test/features/visitors/domain/usecases/parking_visitor_usecases.dart';
import 'package:test/features/visitors/presentation/controllers/parking_visitor_controller.dart';

import '../parking/support/parking_test_support.dart';

ParkingVisitorController buildController(FakeParkingRemoteDataSource remote) {
  return ParkingVisitorController(
    ParkingVisitorUseCases(ParkingVisitorRepositoryImpl(remote)),
  );
}

VisitorRegistrationRequest buildRegistration({String name = 'Aung Aung'}) {
  return VisitorRegistrationRequest(
    name: name,
    visitFrom: DateTime.utc(2026, 12, 18, 9),
    visitTo: DateTime.utc(2026, 12, 18, 12),
    hasVehicle: false,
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
}
