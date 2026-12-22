import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_parking_request.dart';
import 'package:test/features/visitors/domain/entities/visitor_registration.dart';

Map<String, dynamic> visitorJson({
  int id = 7,
  String state = 'submitted',
  String? slot,
  bool includeCheckFields = false,
  String? checkIn,
  String? checkOut,
}) {
  return <String, dynamic>{
    if (includeCheckFields) 'check_in': checkIn,
    if (includeCheckFields) 'check_out': checkOut,
    'id': id,
    'reference': 'VIS/2026/0007',
    'name': 'Aung Aung',
    'phone': '09 123 456 789',
    'state': state,
    'visit_from': '2026-12-20T09:00:00+06:30',
    'visit_to': '2026-12-20T12:00:00+06:30',
    'host_unit': 'Tower A - 1001',
    'has_vehicle': true,
    'plate_number': 'YGN-1234',
    'vehicle_brand': 'Toyota',
    'vehicle_model': 'Prius',
    'vehicle_color': 'Black',
    'note': 'Family visit',
    'parking_request_id': 21,
    'parking_state': 'allotted',
    'pass_url': '/parking/visitors/7/pass',
    'parking_request': {
      'id': 21,
      'name': 'Visitor Parking',
      'state': 'allotted',
      'visitor_name': 'Aung Aung',
      'plate_number': 'YGN-1234',
      'tower': 'Tower A',
      'slot': slot,
      'visit_from': '2026-12-20T09:00:00Z',
      'visit_to': '2026-12-20T12:00:00Z',
      'check_in': null,
      'check_out': null,
      'can_cancel': true,
      'pass_url': '/parking/requests/21/receipt',
    },
    'can_cancel': true,
  };
}

void main() {
  group('VisitorSummary', () {
    test('parses the documented summary fields', () {
      final visitor = VisitorSummary.fromJson(visitorJson());

      expect(visitor.id, 7);
      expect(visitor.reference, 'VIS/2026/0007');
      expect(visitor.name, 'Aung Aung');
      expect(visitor.phone, '09 123 456 789');
      expect(visitor.stateValue, 'submitted');
      expect(visitor.stateLabel, 'Submitted');
      expect(visitor.hostUnit, 'Tower A - 1001');
      expect(visitor.hasVehicle, isTrue);
      expect(visitor.plateNumber, 'YGN-1234');
      expect(visitor.parkingRequestId, 21);
      expect(visitor.parkingState, 'allotted');
      expect(visitor.passUrl, '/parking/visitors/7/pass');
      // The API instant carries an offset; it is stored as UTC.
      expect(visitor.visitFrom, DateTime.utc(2026, 12, 20, 2, 30));
      expect(visitor.visitFrom!.isUtc, isTrue);
    });

    test('keeps unknown states raw instead of inventing one', () {
      final visitor = VisitorSummary.fromJson(visitorJson(state: 'new'));

      expect(visitor.stateValue, 'new');
      expect(visitor.stateLabel, 'New');
      expect(visitor.isCancellable, isTrue);
    });

    test('counts an upcoming visit and excludes cancelled ones', () {
      final visitor = VisitorSummary.fromJson(visitorJson());
      final now = DateTime.utc(2026, 12, 19);

      expect(visitor.isUpcomingAt(now), isTrue);

      final cancelled = VisitorSummary.fromJson(
        visitorJson(state: 'cancelled'),
      );
      expect(cancelled.isUpcomingAt(now), isFalse);
      expect(cancelled.isCancellable, isFalse);

      final past = VisitorSummary.fromJson(visitorJson());
      expect(past.isUpcomingAt(DateTime.utc(2026, 12, 21)), isFalse);
    });

    test('missing check-in/out fields mean no evidence', () {
      final visitor = VisitorSummary.fromJson(visitorJson());

      expect(visitor.checkIn, isNull);
      expect(visitor.checkOut, isNull);
      expect(visitor.hasCheckInOutEvidence, isFalse);
    });

    test('explicit null check-in/out fields are evidence', () {
      final visitor = VisitorSummary.fromJson(
        visitorJson(includeCheckFields: true),
      );

      expect(visitor.checkIn, isNull);
      expect(visitor.checkOut, isNull);
      expect(visitor.hasCheckInOutEvidence, isTrue);
    });

    test('check-in/out timestamps parse as UTC', () {
      final visitor = VisitorSummary.fromJson(
        visitorJson(
          includeCheckFields: true,
          checkIn: '2026-12-20T09:10:00+06:30',
          checkOut: '2026-12-20T12:05:00+06:30',
        ),
      );

      expect(visitor.checkIn, DateTime.utc(2026, 12, 20, 2, 40));
      expect(visitor.checkOut, DateTime.utc(2026, 12, 20, 5, 35));
      expect(visitor.hasCheckInOutEvidence, isTrue);
    });

    test('tolerates missing optional values', () {
      final visitor = VisitorSummary.fromJson(<String, dynamic>{
        'name': 'Su Su',
        'phone': null,
        'has_vehicle': false,
      });

      expect(visitor.id, isNull);
      expect(visitor.phone, isNull);
      expect(visitor.stateValue, '');
      expect(visitor.stateLabel, 'Unknown');
      expect(visitor.visitFrom, isNull);
      expect(visitor.hasVehicle, isFalse);
    });
  });

  group('VisitorDetail', () {
    test('parses can_cancel and the nested parking request', () {
      final detail = VisitorDetail.fromJson(visitorJson());

      expect(detail.canCancel, isTrue);
      expect(detail.parkingRequest, isNotNull);
      expect(detail.parkingRequest!.id, 21);
      expect(detail.parkingRequest!.stateLabel, 'Allocated');
      expect(detail.parkingRequest!.slot, isNull);
      expect(detail.parkingRequest!.hasAssignedSlot, isFalse);
      expect(detail.parkingRequest!.canCancel, isTrue);
    });

    test('keeps the parking request null when the API sends none', () {
      final json = visitorJson()..remove('parking_request');
      final detail = VisitorDetail.fromJson(json);

      expect(detail.parkingRequest, isNull);
      expect(detail.parkingRequestId, 21);
    });

    test('local cancel gating only blocks on present nested evidence', () {
      const withoutRequest = VisitorDetail(
        id: 7,
        name: 'Aung Aung',
        stateValue: 'submitted',
        canCancel: true,
      );
      expect(withoutRequest.isLocallyCancellable, isTrue);

      final checkedIn = VisitorDetail(
        id: 7,
        name: 'Aung Aung',
        stateValue: 'submitted',
        canCancel: true,
        parkingRequest: VisitorParkingRequest(
          id: 21,
          checkIn: DateTime.utc(2026, 12, 22, 3),
        ),
      );
      expect(checkedIn.isLocallyCancellable, isFalse);

      final checkedOut = VisitorDetail(
        id: 7,
        name: 'Aung Aung',
        stateValue: 'submitted',
        canCancel: true,
        parkingRequest: VisitorParkingRequest(
          id: 21,
          checkIn: DateTime.utc(2026, 12, 22, 3),
          checkOut: DateTime.utc(2026, 12, 22, 5),
        ),
      );
      expect(checkedOut.isLocallyCancellable, isFalse);

      const cancelled = VisitorDetail(
        id: 7,
        name: 'Aung Aung',
        stateValue: 'cancelled',
        canCancel: true,
      );
      expect(cancelled.isLocallyCancellable, isFalse);
    });
  });

  group('VisitorListResponse', () {
    test('parses the pagination envelope', () {
      final response = VisitorListResponse.parse(<String, dynamic>{
        'items': [visitorJson(), visitorJson(id: 8)],
        'page': 1,
        'limit': 20,
        'total': 2,
      });

      expect(response.items.length, 2);
      expect(response.items.last.id, 8);
      expect(response.page, 1);
      expect(response.limit, 20);
      expect(response.total, 2);
    });

    test('rejects an envelope without items or pagination', () {
      expect(
        () => VisitorListResponse.parse(<String, dynamic>{'page': 1}),
        throwsFormatException,
      );
      expect(
        () => VisitorListResponse.parse(<String, dynamic>{'items': []}),
        throwsFormatException,
      );
      expect(() => VisitorListResponse.parse(null), throwsFormatException);
    });
  });

  group('VisitorRegistrationRequest', () {
    test('serializes the documented body in UTC', () {
      final request = VisitorRegistrationRequest(
        name: ' Ko Aung ',
        phone: '0912345678',
        email: 'ko@example.com',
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
      expect(json['email'], 'ko@example.com');
      expect(json['visit_from'], '2026-12-18T09:00:00.000Z');
      expect(json['visit_to'], '2026-12-18T12:00:00.000Z');
      expect(json['has_vehicle'], isTrue);
      expect(json['plate_number'], 'YGN-5678');
      expect(json['vehicle_brand'], 'Honda');
      expect(json['vehicle_model'], 'Civic');
      expect(json['vehicle_color'], 'Black');
      expect(json['note'], 'Family visit');
      expect(json.containsKey('slot_id'), isFalse);
    });

    test('omits empty optionals and vehicle fields without a vehicle', () {
      final request = VisitorRegistrationRequest(
        name: 'Ko Aung',
        visitFrom: DateTime.utc(2026, 12, 18, 9),
        visitTo: DateTime.utc(2026, 12, 18, 12),
        hasVehicle: false,
        plateNumber: 'IGNORED',
        vehicleBrand: ' ',
        slotId: 9,
      );

      final json = request.toJson();

      expect(json.containsKey('phone'), isFalse);
      expect(json.containsKey('plate_number'), isFalse);
      expect(json.containsKey('vehicle_brand'), isFalse);
      expect(json.containsKey('slot_id'), isFalse);
    });

    test('validates required fields and the conditional plate', () {
      VisitorRegistrationRequest build({
        String name = 'Ko Aung',
        bool hasVehicle = true,
        String? plate = 'YGN-5678',
        DateTime? from,
        DateTime? to,
        String? note,
      }) {
        return VisitorRegistrationRequest(
          name: name,
          visitFrom: from ?? DateTime.utc(2026, 12, 18, 9),
          visitTo: to ?? DateTime.utc(2026, 12, 18, 12),
          hasVehicle: hasVehicle,
          plateNumber: plate,
          note: note,
        );
      }

      expect(build(name: '  ').validate(), 'Visitor name is required.');
      expect(
        build(
          from: DateTime.utc(2026, 12, 18, 12),
          to: DateTime.utc(2026, 12, 18, 9),
        ).validate(),
        'Expected departure must be after arrival.',
      );
      expect(
        build(plate: null).validate(),
        'License plate is required when a vehicle is registered.',
      );
      expect(build(hasVehicle: false, plate: null).validate(), isNull);
      expect(
        build(note: 'x' * 501).validate(),
        'The note cannot exceed 500 characters.',
      );
      expect(build(note: 'x' * 500).validate(), isNull);
      expect(
        build().validate(maxVisitHours: 2),
        'The visit cannot exceed 2 hours.',
      );
      expect(build().validate(maxVisitHours: 3), isNull);
    });
  });

  group('VisitorRegistrationResponse', () {
    test('parses a registration that still needs a slot', () {
      final response = VisitorRegistrationResponse.parse(<String, dynamic>{
        'visitor': {'id': 5, 'name': 'Ko Aung'},
        'request': {
          'id': 21,
          'state': 'new',
          'visitor_name': 'Ko Aung',
          'plate_number': 'YGN-5678',
          'tower': 'Tower A',
          'slot': null,
          'can_cancel': true,
        },
        'pass_url': '/parking/visitors/5/pass',
        'available_slots_count': 3,
        'next_action': 'select_slot',
        'estimated_amount': 10.5,
        'is_estimate': true,
      });

      expect(response.visitor.id, 5);
      expect(response.request, isNotNull);
      expect(response.request!.stateValue, 'new');
      expect(response.request!.hasAssignedSlot, isFalse);
      expect(response.passUrl, '/parking/visitors/5/pass');
      expect(response.availableSlotsCount, 3);
      // Raw backend hint only; the UI never treats it as an instruction.
      expect(response.nextAction, 'select_slot');
      expect(response.estimatedAmount, 10.5);
      expect(response.isEstimate, isTrue);
    });

    test('parses a registration without a parking request', () {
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
    });

    test('rejects a response without a visitor', () {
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
