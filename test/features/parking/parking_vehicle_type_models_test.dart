import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/parking_vehicle_type.dart';

void main() {
  test('parses a vehicle type used by available-slot items', () {
    final type = ParkingVehicleType.tryParse({
      'id': 'a23',
      'name': 'Sedan',
      'code': 'sedan',
    });

    expect(type?.id, 'a23');
    expect(type?.name, 'Sedan');
    expect(type?.code, 'sedan');
  });

  test('malformed vehicle types return null instead of being fabricated', () {
    expect(ParkingVehicleType.tryParse(null), isNull);
    expect(ParkingVehicleType.tryParse('nope'), isNull);
    expect(ParkingVehicleType.tryParse(<String, dynamic>{}), isNull);
    expect(
      ParkingVehicleType.tryParse({'name': 'Missing id'}),
      isNull,
    );
  });
}
