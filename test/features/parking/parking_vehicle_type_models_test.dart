import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/parking_vehicle_type.dart';

import 'support/parking_test_support.dart';

void main() {
  test('parses the vehicle type catalogue', () {
    final response = ParkingVehicleTypesResponse.parse(sampleVehicleTypesJson);

    expect(response.items.length, 6);
    expect(response.items.first.id, '1');
    expect(response.items.first.name, 'Sedan (Saloon)');
    expect(response.items.first.code, 'sedan');
    expect(response.items.last.code, 'convertible');
  });

  test('non-numeric API ids are kept verbatim', () {
    final response = ParkingVehicleTypesResponse.parse({
      'items': [
        {'id': 'a23', 'name': 'Sedan', 'code': 'sedan'},
        {'id': 7, 'name': 'SUV', 'code': 'suv'},
      ],
    });

    expect(response.items.map((item) => item.id), ['a23', '7']);
  });

  test('an empty catalogue is valid', () {
    final response = ParkingVehicleTypesResponse.parse({'items': <Object?>[]});

    expect(response.items, isEmpty);
  });

  test('malformed entries are dropped, not fabricated', () {
    final response = ParkingVehicleTypesResponse.parse({
      'items': [
        {'id': 1, 'name': 'Sedan', 'code': 'sedan'},
        {'name': 'Missing id', 'code': 'x'},
        'nope',
      ],
    });

    expect(response.items.length, 1);
    expect(response.items.single.id, '1');
  });

  test('a non-list payload is rejected', () {
    expect(
      () => ParkingVehicleTypesResponse.parse('nope'),
      throwsFormatException,
    );
    expect(
      () => ParkingVehicleTypesResponse.parse({'items': 'nope'}),
      throwsFormatException,
    );
  });
}
