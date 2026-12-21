import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/core/network/dio_api_service.dart';
import 'package:test/features/parking/data/datasources/parking_remote_data_source.dart';
import 'package:test/features/visitors/data/datasources/parking_visitor_remote_data_source.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/entities/parking.dart';
import 'package:test/features/parking/domain/entities/parking_slot.dart';
import 'package:test/features/parking/domain/entities/parking_visitor.dart';
import 'package:test/features/parking/domain/entities/parking_vehicle_type.dart';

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

/// One `GET /parking/requests` item, with overridable fields.
Map<String, dynamic> guestRequestJson({
  int id = 21,
  String state = 'confirm',
  String visitorName = 'Aung Aung',
  String plateNumber = 'YGN-1234',
  String slot = 'P-01',
  String? passUrl = 'https://example.com/pass/21',
  bool canCancel = true,
  String? checkIn,
  String? checkOut,
}) {
  return <String, dynamic>{
    'id': id,
    'name': 'Guest Parking',
    'state': state,
    'visitor_name': visitorName,
    'plate_number': plateNumber,
    'tower': 'Tower A',
    'slot': slot,
    'visit_from': '2026-12-16T09:00:00Z',
    'visit_to': '2026-12-16T13:00:00Z',
    'check_in': checkIn,
    'check_out': checkOut,
    'can_cancel': canCancel,
    'pass_url': passUrl,
  };
}

Map<String, dynamic> guestRequestsJson({
  List<Map<String, dynamic>>? items,
  int page = 1,
  int limit = 20,
  int? total,
}) {
  final list = items ?? [guestRequestJson()];
  return <String, dynamic>{
    'items': list,
    'page': page,
    'limit': limit,
    'total': total ?? list.length,
  };
}

Map<String, dynamic> guestRequestDetailsJson({
  int id = 21,
  double? balance,
  String? passUrl = 'https://example.com/pass/21',
  bool canCancel = true,
}) {
  return <String, dynamic>{
    ...guestRequestJson(id: id, passUrl: passUrl, canCancel: canCancel),
    'host_unit': 'Tower A - 1001',
    'host_resident': 'Alex Johnson',
    'location': 'Basement 1',
    'zone': 'Resident Zone A',
    'duration_hours': 4,
    'computed_amount': 10.0,
    'amount_paid': 0.0,
    'balance': balance,
    'created_at': '2026-12-15T10:00:00Z',
  };
}

/// Vehicle type catalogue fixture for `GET /parking/vehicle-types`.
const Map<String, dynamic> sampleVehicleTypesJson = <String, dynamic>{
  'items': [
    {'id': 1, 'name': 'Sedan (Saloon)', 'code': 'sedan'},
    {'id': 2, 'name': 'SUV', 'code': 'suv'},
    {'id': 3, 'name': 'Hatchback', 'code': 'hatchback'},
    {'id': 4, 'name': 'Coupe', 'code': 'coupe'},
    {'id': 5, 'name': 'Station Wagon', 'code': 'wagon'},
    {'id': 6, 'name': 'Convertible', 'code': 'convertible'},
  ],
};

ParkingVehicleTypesResponse sampleVehicleTypes() =>
    ParkingVehicleTypesResponse.parse(sampleVehicleTypesJson);

/// In-memory remote data source for widget and controller tests.
class FakeParkingRemoteDataSource
    implements ParkingRemoteDataSource, ParkingVisitorRemoteDataSource {
  FakeParkingRemoteDataSource({MyParkingResponse? response})
    : response = response ?? sampleMyParking();

  MyParkingResponse response;
  Object? error;

  /// When set, the call waits for the test to complete it, which lets a test
  /// observe the loading state or a second in-flight call.
  Completer<MyParkingResponse>? pending;

  int calls = 0;

  GuestParkingRequestsResponse listResponse =
      const GuestParkingRequestsResponse(
        items: [],
        page: 1,
        limit: 20,
        total: 0,
      );
  GuestParkingRequestDetails? detailsResponse =
      GuestParkingRequestDetails.fromJson(guestRequestDetailsJson());
  Object? listError;
  Object? detailsError;

  /// Optional gates so a test can observe concurrent calls.
  Completer<GuestParkingRequestsResponse>? listPending;
  Completer<GuestParkingRequestDetails>? detailsPending;

  int listCalls = 0;
  int detailCalls = 0;
  final List<({int page, int limit})> listRequests = [];
  final List<int> detailIds = [];

  VisitorListResponse visitorsListResponse = const VisitorListResponse(
    items: [],
    page: 1,
    limit: 20,
    total: 0,
  );
  VisitorDetail visitorDetailResponse = const VisitorDetail(
    id: 7,
    name: 'Ko Aung',
    stateValue: 'submitted',
  );
  VisitorSummary cancelVisitorResponse = const VisitorSummary(
    id: 7,
    name: 'Ko Aung',
    stateValue: 'cancelled',
  );
  AvailableSlotsResponse availableSlotsResponse =
      const AvailableSlotsResponse(items: [], page: 1, limit: 20, total: 0);
  GuestParkingRequestSummary slotSelectionResponse =
      GuestParkingRequestSummary.fromJson(
        guestRequestJson(id: 21, state: 'allotted', slot: 'P-01'),
      );
  GuestParkingRequestSummary requestCancelResponse =
      GuestParkingRequestSummary.fromJson(
        guestRequestJson(id: 21, state: 'cancelled'),
      );
  ApiBinaryResponse binaryResponse = ApiBinaryResponse(
    bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 visitor pass')),
    contentType: 'application/pdf',
    contentDisposition: 'attachment; filename="Visitor-Pass-VIS-7.pdf"',
  );

  Object? visitorsListError;
  Object? visitorDetailError;
  Object? visitorCancelError;
  Object? visitorPassError;
  Object? slotsError;
  /// Records every query sent to the slots endpoint, for mode/pagination tests.
  final List<SlotQuery> slotQueries = [];
  /// When true, each call waits on its own completer in [pendingSlotCalls].
  bool holdSlots = false;
  final List<Completer<AvailableSlotsResponse>> pendingSlotCalls = [];
  Object? slotSelectionError;
  Object? receiptError;
  Object? requestCancelError;

  int visitorsListCalls = 0;
  int visitorDetailCalls = 0;
  int visitorCancelCalls = 0;
  int visitorPassCalls = 0;
  int slotsCalls = 0;
  int slotSelectionCalls = 0;
  int receiptCalls = 0;
  int requestCancelCalls = 0;
  final List<String> idempotencyKeys = [];
  final List<int> cancelledVisitorIds = [];
  final List<int> passVisitorIds = [];
  final List<int> receiptRequestIds = [];
  final List<int> cancelledRequestIds = [];
  final List<String?> cancelReasons = [];
  final List<Map<String, dynamic>?> slotBodies = [];

  VisitorRegistrationResponse registrationResponse =
      VisitorRegistrationResponse(
        visitor: const VisitorSummary(id: 5, name: 'Ko Aung'),
        request: VisitorParkingRequest.fromJson(
          guestRequestJson(id: 21, state: 'new', slot: ''),
        ),
        passUrl: '/parking/visitors/5/pass',
        availableSlotsCount: 3,
        nextAction: 'select_slot',
      );
  Object? registrationError;
  Completer<VisitorRegistrationResponse>? registrationPending;
  int registrationCalls = 0;
  final List<VisitorRegistrationRequest> registrations = [];

  ParkingVehicleTypesResponse vehicleTypesResponse = sampleVehicleTypes();
  Object? vehicleTypesError;
  int vehicleTypesCalls = 0;
  Completer<ParkingVehicleTypesResponse>? vehicleTypesPending;

  @override
  Future<MyParkingResponse> getMyParking() {
    calls++;
    final failure = error;
    if (failure != null) return Future<MyParkingResponse>.error(failure);
    final waiting = pending;
    if (waiting != null) return waiting.future;
    return Future<MyParkingResponse>.value(response);
  }

  @override
  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  }) {
    listCalls++;
    listRequests.add((page: page, limit: limit));
    final failure = listError;
    if (failure != null) {
      return Future<GuestParkingRequestsResponse>.error(failure);
    }
    final waiting = listPending;
    if (waiting != null) return waiting.future;
    return Future<GuestParkingRequestsResponse>.value(listResponse);
  }

  @override
  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id) {
    detailCalls++;
    detailIds.add(id);
    final failure = detailsError;
    if (failure != null) {
      return Future<GuestParkingRequestDetails>.error(failure);
    }
    final waiting = detailsPending;
    if (waiting != null) return waiting.future;
    return Future<GuestParkingRequestDetails>.value(detailsResponse!);
  }

  @override
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) {
    registrationCalls++;
    registrations.add(request);
    if (idempotencyKey != null) idempotencyKeys.add(idempotencyKey);
    final failure = registrationError;
    if (failure != null) {
      return Future<VisitorRegistrationResponse>.error(failure);
    }
    final waiting = registrationPending;
    if (waiting != null) return waiting.future;
    return Future<VisitorRegistrationResponse>.value(registrationResponse);
  }

  @override
  Future<ParkingVehicleTypesResponse> getVehicleTypes() {
    vehicleTypesCalls++;
    final failure = vehicleTypesError;
    if (failure != null) {
      return Future<ParkingVehicleTypesResponse>.error(failure);
    }
    final waiting = vehicleTypesPending;
    if (waiting != null) return waiting.future;
    return Future<ParkingVehicleTypesResponse>.value(vehicleTypesResponse);
  }

  @override
  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  }) {
    visitorsListCalls++;
    final failure = visitorsListError;
    if (failure != null) return Future<VisitorListResponse>.error(failure);
    return Future<VisitorListResponse>.value(visitorsListResponse);
  }

  @override
  Future<VisitorDetail> getVisitor(int id) {
    visitorDetailCalls++;
    final failure = visitorDetailError;
    if (failure != null) return Future<VisitorDetail>.error(failure);
    return Future<VisitorDetail>.value(visitorDetailResponse);
  }

  @override
  Future<VisitorSummary> cancelVisitor(int id) {
    visitorCancelCalls++;
    cancelledVisitorIds.add(id);
    final failure = visitorCancelError;
    if (failure != null) return Future<VisitorSummary>.error(failure);
    return Future<VisitorSummary>.value(cancelVisitorResponse);
  }

  @override
  Future<ApiBinaryResponse> getVisitorPass(int id) {
    visitorPassCalls++;
    passVisitorIds.add(id);
    final failure = visitorPassError;
    if (failure != null) return Future<ApiBinaryResponse>.error(failure);
    return Future<ApiBinaryResponse>.value(binaryResponse);
  }

  @override
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  }) {
    slotsCalls++;
    slotQueries.add(query);
    final failure = slotsError;
    if (failure != null) return Future<AvailableSlotsResponse>.error(failure);
    if (holdSlots) {
      final completer = Completer<AvailableSlotsResponse>();
      pendingSlotCalls.add(completer);
      return completer.future;
    }
    return Future<AvailableSlotsResponse>.value(availableSlotsResponse);
  }

  @override
  Future<GuestParkingRequestSummary> selectParkingSlot({
    required int slotId,
    int? requestId,
    required String idempotencyKey,
  }) {
    slotSelectionCalls++;
    idempotencyKeys.add(idempotencyKey);
    slotBodies.add({'slot_id': slotId, 'request_id': requestId});
    final failure = slotSelectionError;
    if (failure != null) {
      return Future<GuestParkingRequestSummary>.error(failure);
    }
    return Future<GuestParkingRequestSummary>.value(slotSelectionResponse);
  }

  @override
  Future<ApiBinaryResponse> getParkingReceipt(int requestId) {
    receiptCalls++;
    receiptRequestIds.add(requestId);
    final failure = receiptError;
    if (failure != null) return Future<ApiBinaryResponse>.error(failure);
    return Future<ApiBinaryResponse>.value(binaryResponse);
  }

  @override
  Future<GuestParkingRequestSummary> cancelParkingRequest(
    int requestId, {
    String? reason,
  }) {
    requestCancelCalls++;
    cancelledRequestIds.add(requestId);
    cancelReasons.add(reason);
    final failure = requestCancelError;
    if (failure != null) {
      return Future<GuestParkingRequestSummary>.error(failure);
    }
    return Future<GuestParkingRequestSummary>.value(requestCancelResponse);
  }

  @override
  Future<ParkingSlotRequest> submitSlotRequest(
    ParkingSlotRequest request,
  ) async => request;

  @override
  Future<ParkingSlotRequestsResponse> getRentalParking() async =>
      const ParkingSlotRequestsResponse(requests: []);
}
