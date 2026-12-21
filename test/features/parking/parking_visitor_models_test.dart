import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/parking/domain/entities/parking_visitor.dart';

import 'support/parking_test_support.dart';

VisitorRegistrationRequest buildRequest({
  String name = 'Ko Aung',
  bool hasVehicle = true,
  String? plate = 'YGN-5678',
  String? vehicleTypeCode = 'sedan',
  String? vehicleModel = 'Toyota Prius',
  String? note,
  DateTime? from,
  DateTime? to,
}) {
  return VisitorRegistrationRequest(
    name: name,
    visitFrom: from ?? DateTime.utc(2026, 12, 18, 9),
    visitTo: to ?? DateTime.utc(2026, 12, 18, 12),
    hasVehicle: hasVehicle,
    plateNumber: plate,
    vehicleTypeCode: vehicleTypeCode,
    vehicleModel: vehicleModel,
    note: note,
  );
}

void main() {
  group('VisitorRegistrationRequest', () {
    test('serializes the documented body', () {
      final request = VisitorRegistrationRequest(
        name: ' Ko Aung ',
        phone: '0912345678',
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        hasVehicle: true,
        plateNumber: ' YGN-5678 ',
        vehicleBrand: 'Honda',
        vehicleModel: 'Civic',
        vehicleColor: 'Black',
        note: 'Family visit',
      );

      final json = request.toJson();

      expect(json['name'], 'Ko Aung');
      expect(json['phone'], '0912345678');
      expect(json['visit_from'], '2026-12-18T09:00:00.000Z');
      expect(json['visit_to'], '2026-12-18T12:00:00.000Z');
      expect(json['has_vehicle'], isTrue);
      expect(json['plate_number'], 'YGN-5678');
      expect(json['vehicle_brand'], 'Honda');
      expect(json['vehicle_model'], 'Civic');
      expect(json['vehicle_color'], 'Black');
      expect(json['note'], 'Family visit');
      // Email was not provided, so it is omitted rather than sent as empty.
      expect(json.containsKey('email'), isFalse);
    });

    test('omits empty optional values and the plate without a vehicle', () {
      final request = VisitorRegistrationRequest(
        name: 'Ko Aung',
        phone: '   ',
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        hasVehicle: false,
        plateNumber: 'IGNORED',
        vehicleBrand: ' ',
      );

      final json = request.toJson();

      expect(json['has_vehicle'], isFalse);
      expect(json.containsKey('phone'), isFalse);
      expect(json.containsKey('plate_number'), isFalse);
      expect(json.containsKey('vehicle_brand'), isFalse);
    });

    test('serializes a non-UTC instant as its UTC value', () {
      final local = DateTime(2026, 12, 18, 9);
      final json = buildRequest(
        from: local,
        to: local.add(const Duration(hours: 2)),
      ).toJson();

      expect(json['visit_from'], local.toUtc().toIso8601String());
      expect(
        json['visit_to'],
        local.add(const Duration(hours: 2)).toUtc().toIso8601String(),
      );
    });

    test(
      'serializes vehicle_type as the type code and vehicle_model trimmed',
      () {
        final without = buildRequest(
          hasVehicle: false,
          vehicleTypeCode: null,
          vehicleModel: null,
        );
        expect(without.toJson().containsKey('vehicle_type'), isFalse);
        expect(without.toJson().containsKey('vehicle_model'), isFalse);

        final withType = VisitorRegistrationRequest(
          name: 'Ko Aung',
          visitFrom: DateTime.utc(2026, 12, 18, 9),
          visitTo: DateTime.utc(2026, 12, 18, 12),
          hasVehicle: true,
          plateNumber: 'YGN-5678',
          vehicleTypeCode: 'sedan',
          vehicleModel: '  Toyota Prius  ',
        );
        expect(withType.toJson()['vehicle_type'], 'sedan');
        expect(withType.toJson()['vehicle_model'], 'Toyota Prius');
      },
    );

    test('omits vehicle_type and vehicle_model without a vehicle', () {
      final json = buildRequest(
        hasVehicle: false,
        plate: null,
        vehicleTypeCode: 'sedan',
        vehicleModel: 'Toyota Prius',
      ).toJson();

      expect(json['has_vehicle'], isFalse);
      expect(json.containsKey('vehicle_type'), isFalse);
      expect(json.containsKey('vehicle_model'), isFalse);
      expect(json.containsKey('plate_number'), isFalse);
    });

    test('serializes slot_id only with a vehicle', () {
      final withSlot = VisitorRegistrationRequest(
        name: 'Ko Aung',
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        hasVehicle: true,
        plateNumber: 'YGN-5678',
        vehicleTypeCode: 'sedan',
        vehicleModel: 'Prius',
        slotId: 9,
      );
      expect(withSlot.toJson()['slot_id'], 9);

      final withoutVehicle = VisitorRegistrationRequest(
        name: 'Ko Aung',
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        hasVehicle: false,
        slotId: 9,
      );
      expect(withoutVehicle.toJson().containsKey('slot_id'), isFalse);
    });

    test('validates required fields and the maximum duration', () {
      expect(buildRequest(name: '  ').validate(), 'Visitor name is required.');
      expect(
        buildRequest(
          from: DateTime.utc(2026, 12, 18, 12),
          to: DateTime.utc(2026, 12, 18, 9),
        ).validate(),
        'Expected departure must be after arrival.',
      );
      expect(
        buildRequest(hasVehicle: true, plate: null).validate(),
        'License plate is required when a vehicle is registered.',
      );
      // Vehicle type and model are optional in the documented contract.
      expect(buildRequest(vehicleTypeCode: null).validate(), isNull);
      expect(buildRequest(vehicleModel: null).validate(), isNull);
      // A visitor without a vehicle does not need a plate.
      expect(
        buildRequest(hasVehicle: false, plate: null).validate(),
        isNull,
      );
      expect(
        buildRequest(note: 'x' * 501).validate(),
        'The note cannot exceed 500 characters.',
      );
      expect(buildRequest(note: 'x' * 500).validate(), isNull);
      expect(
        buildRequest().validate(maxVisitHours: 2),
        'The visit cannot exceed 2 hours.',
      );
      expect(buildRequest().validate(maxVisitHours: 3), isNull);
    });
  });

  group('VisitorRegistrationResponse', () {
    test('parses the registration response', () {
      final response = VisitorRegistrationResponse.parse(<String, dynamic>{
        'visitor': {'id': 5, 'name': 'Ko Aung', 'phone': '0912345678'},
        'request': guestRequestJson(id: 21, state: 'new', slot: ''),
        'pass_url': '/parking/visitors/5/pass',
        'available_slots_count': 3,
        'next_action': 'select_slot',
        'estimated_amount': 10.5,
        'is_estimate': true,
      });

      expect(response.visitor.id, 5);
      expect(response.visitor.name, 'Ko Aung');
      expect(response.request?.id, 21);
      // `new` is preserved raw and labelled neutrally: it is not assumed
      // pending or confirmed.
      expect(response.request?.stateValue, 'new');
      expect(response.request?.stateLabel, 'New');
      expect(response.request?.slot, isNull);
      expect(response.request?.hasAssignedSlot, isFalse);
      expect(response.passUrl, '/parking/visitors/5/pass');
      expect(response.availableSlotsCount, 3);
      expect(response.nextAction, 'select_slot');
      expect(response.estimatedAmount, 10.5);
      expect(response.isEstimate, isTrue);
    });

    test('handles a nullable request for a visitor without a vehicle', () {
      final response = VisitorRegistrationResponse.parse(<String, dynamic>{
        'visitor': {'id': 6, 'name': 'Su Su'},
        'request': null,
        'pass_url': null,
        'available_slots_count': null,
        'next_action': null,
      });

      expect(response.request, isNull);
      expect(response.passUrl, isNull);
      expect(response.availableSlotsCount, isNull);
      expect(response.nextAction, isNull);
      expect(response.visitor.id, 6);
    });

    test('a missing visitor is rejected instead of fabricated', () {
      expect(
        () => VisitorRegistrationResponse.parse(<String, dynamic>{
          'request': null,
        }),
        throwsFormatException,
      );
      expect(
        () => VisitorRegistrationResponse.parse(null),
        throwsFormatException,
      );
    });
  });
}
