import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/parking_visitor.dart';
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

VisitorRegistrationRequest buildRequest({
  String name = 'Ko Aung',
  bool hasVehicle = true,
  String? plate = 'YGN-5678',
  String? vehicleTypeCode = 'sedan',
  String? vehicleModel = 'Prius',
  String? note,
}) {
  return VisitorRegistrationRequest(
    name: name,
    visitFrom: DateTime.utc(2026, 12, 18, 9),
    visitTo: DateTime.utc(2026, 12, 18, 12),
    hasVehicle: hasVehicle,
    plateNumber: plate,
    vehicleTypeCode: vehicleTypeCode,
    vehicleModel: vehicleModel,
    note: note,
  );
}

void main() {
  test('registers the visitor and refreshes the request list', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    final response = await controller.registerVisitor(buildRequest());

    expect(response, isNotNull);
    expect(controller.lastVisitorRegistration.value?.visitor.id, 5);
    expect(controller.visitorRegistrationError.value, isNull);
    // One initial list load (from the registration refresh) plus the fake's
    // own call after the mutation.
    expect(remote.listCalls, 1);
    expect(remote.registrationCalls, 1);
  });

  test('rejects an invalid registration without calling the API', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    final response = await controller.registerVisitor(
      buildRequest(plate: null),
    );

    expect(response, isNull);
    expect(
      controller.visitorRegistrationError.value,
      'License plate is required when a vehicle is registered.',
    );
    expect(remote.registrationCalls, 0);
  });

  test('maps API failures to resident-friendly messages', () async {
    final remote = FakeParkingRemoteDataSource()
      ..registrationError = const ApiException(
        'You have overdue invoices.',
        kind: ApiFailureKind.server,
        statusCode: 409,
      );
    final controller = buildController(remote);

    final response = await controller.registerVisitor(buildRequest());

    expect(response, isNull);
    expect(
      controller.visitorRegistrationError.value,
      'You have overdue invoices.',
    );
  });

  test('duplicate submissions are ignored while one is in flight', () async {
    final remote = FakeParkingRemoteDataSource()
      ..registrationPending = Completer<VisitorRegistrationResponse>();
    final controller = buildController(remote);

    final first = controller.registerVisitor(buildRequest());
    final second = controller.registerVisitor(buildRequest());

    expect(remote.registrationCalls, 1);

    remote.registrationPending!.complete(remote.registrationResponse);
    expect(await first, isNotNull);
    expect(await second, isNull);
  });

  test('vehicle types are loaded once', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);

    await controller.loadVehicleTypes();
    await controller.loadVehicleTypes();

    expect(remote.vehicleTypesCalls, 1);
    expect(controller.vehicleTypes.length, 6);
    expect(controller.vehicleTypesError.value, isNull);
  });
}
