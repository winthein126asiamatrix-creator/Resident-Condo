import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/my_parking.dart';

import 'support/parking_test_support.dart';

void main() {
  test('parses the provided API fixture', () {
    final response = sampleMyParking();

    expect(response.unitId, 12);
    expect(response.unit, 'Tower A - 1001');
    expect(response.tower, 'Tower A');
    expect(response.maxVisitHours, 72);
    expect(response.allocations.length, 2);

    final first = response.allocations.first;
    expect(first.id, 3);
    expect(first.slot, 'B1-A-012');
    expect(first.zone?.id, 1);
    expect(first.zone?.name, 'Resident Zone A');
    expect(first.free, isTrue);
    expect(first.permanent, isTrue);

    final second = response.allocations.last;
    expect(second.id, 15);
    expect(second.slot, 'B1-A-020');
    expect(second.free, isFalse);
    expect(second.permanent, isFalse);
  });

  test('empty allocations are valid', () {
    final json = Map<String, dynamic>.from(sampleMyParkingJson)
      ..['allocations'] = <Object?>[];
    final response = MyParkingResponse.parse(json);

    expect(response.allocations, isEmpty);
    expect(response.unitId, 12);
  });

  test('missing allocations are treated as empty', () {
    final json = Map<String, dynamic>.from(sampleMyParkingJson)
      ..remove('allocations');

    expect(MyParkingResponse.parse(json).allocations, isEmpty);
  });

  test('nullable tower and zone are handled', () {
    final json = Map<String, dynamic>.from(sampleMyParkingJson)
      ..['tower'] = null
      ..['allocations'] = [
        {
          'id': 7,
          'slot': 'B2-001',
          'zone': null,
          'free': false,
          'permanent': true,
        },
      ];
    final response = MyParkingResponse.parse(json);

    expect(response.tower, isNull);
    expect(response.allocations.single.zone, isNull);
  });

  test('permanent and rented allocations keep their own flag', () {
    final response = sampleMyParking();

    expect(response.allocations.map((allocation) => allocation.permanent), [
      true,
      false,
    ]);
  });

  test('free is preserved as sent, never converted to occupancy', () {
    final response = sampleMyParking();

    // `free` is the backend default-slot flag; the model exposes nothing
    // named available/occupied.
    expect(response.allocations.map((allocation) => allocation.free), [
      true,
      false,
    ]);
  });

  test('missing unit_id is rejected', () {
    final json = Map<String, dynamic>.from(sampleMyParkingJson)
      ..remove('unit_id');

    expect(() => MyParkingResponse.parse(json), throwsFormatException);
  });

  test('non-map payloads are rejected', () {
    expect(() => MyParkingResponse.parse(null), throwsFormatException);
    expect(() => MyParkingResponse.parse('nope'), throwsFormatException);
  });

  test('toJson round-trips for caching', () {
    final response = sampleMyParking();
    final restored = MyParkingResponse.parse(response.toJson());

    expect(restored.unitId, response.unitId);
    expect(restored.unit, response.unit);
    expect(restored.tower, response.tower);
    expect(restored.maxVisitHours, response.maxVisitHours);
    expect(restored.allocations.length, 2);
    expect(restored.allocations.first.slot, 'B1-A-012');
    expect(restored.allocations.first.zone?.name, 'Resident Zone A');
    expect(restored.allocations.first.permanent, isTrue);
    expect(restored.allocations.last.permanent, isFalse);
  });
}
