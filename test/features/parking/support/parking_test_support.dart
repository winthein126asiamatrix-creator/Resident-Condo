import 'dart:async';

import 'package:test/features/parking/data/datasources/parking_remote_data_source.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';

/// The verified `GET /parking/my` response fixture.
const Map<String, dynamic> sampleMyParkingJson = <String, dynamic>{
  'unit_id': 12,
  'unit': 'Tower A - 1001',
  'tower': 'Tower A',
  'max_visit_hours': 72,
  'allocations': [
    {
      'id': 3,
      'slot': 'B1-A-012',
      'zone': {'id': 1, 'name': 'Resident Zone A'},
      'free': true,
      'permanent': true,
    },
    {
      'id': 15,
      'slot': 'B1-A-020',
      'zone': {'id': 1, 'name': 'Resident Zone A'},
      'free': false,
      'permanent': false,
    },
  ],
};

MyParkingResponse sampleMyParking() {
  return MyParkingResponse.parse(sampleMyParkingJson);
}

MyParkingResponse emptyMyParking() {
  return const MyParkingResponse(
    unitId: 12,
    unit: 'Tower A - 1001',
    allocations: [],
  );
}

/// In-memory remote data source for widget and controller tests.
class FakeParkingRemoteDataSource implements ParkingRemoteDataSource {
  FakeParkingRemoteDataSource({MyParkingResponse? response})
    : response = response ?? sampleMyParking();

  MyParkingResponse response;
  Object? error;

  /// When set, the call waits for the test to complete it, which lets a test
  /// observe the loading state or a second in-flight call.
  Completer<MyParkingResponse>? pending;

  int calls = 0;

  @override
  Future<MyParkingResponse> getMyParking() {
    calls++;
    final failure = error;
    if (failure != null) return Future<MyParkingResponse>.error(failure);
    final waiting = pending;
    if (waiting != null) return waiting.future;
    return Future<MyParkingResponse>.value(response);
  }
}
