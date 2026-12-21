import 'package:dio/dio.dart';
import 'package:test/features/parking/domain/entities/parking.dart';

import '../../../../core/network/api_end_points.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/parking_vehicle_type.dart';

/// Reads and mutates the resident's parking data through the backend.
///
/// The API implementation goes through the shared [DioApiService], so
/// authentication, token refresh, logging, timeouts and error translation are
/// exactly the same as every other feature.
abstract interface class ParkingRemoteDataSource {
  Future<MyParkingResponse> getMyParking();

  Future<ParkingVehicleTypesResponse> getVehicleTypes();

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  });

  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  });

  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id);

  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  });

  Future<GuestParkingRequestSummary> selectParkingSlot({
    required int slotId,
    int? requestId,
    required String idempotencyKey,
  });

  Future<ApiBinaryResponse> getParkingReceipt(int requestId);

  Future<GuestParkingRequestSummary> cancelParkingRequest(
    int requestId, {
    String? reason,
  });
  
  Future<ParkingSlotRequest> submitSlotRequest(
    ParkingSlotRequest request);


  Future<ParkingSlotRequestsResponse> getRentalParking(
  );


}

class ApiParkingRemoteDataSource implements ParkingRemoteDataSource {
  const ApiParkingRemoteDataSource(this._service);

  final DioApiService _service;

  @override
  Future<MyParkingResponse> getMyParking() {
    return _service.get<MyParkingResponse>(
      ApiEndPoints.parkingMy,
      parse: MyParkingResponse.parse,
    );
  }

  @override
  Future<ParkingVehicleTypesResponse> getVehicleTypes() {
    return _service.get<ParkingVehicleTypesResponse>(
      ApiEndPoints.parkingVehicleTypes,
      parse: ParkingVehicleTypesResponse.parse,
    );
  }

  @override
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) {
    return _service.post<VisitorRegistrationResponse>(
      ApiEndPoints.parkingVisitors,
      data: request.toJson(),
      options: _idempotencyOptions(idempotencyKey),
      parse: VisitorRegistrationResponse.parse,
    );
  }

  @override
  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  }) {
    return _service.get<GuestParkingRequestsResponse>(
      ApiEndPoints.parkingRequests,
      query: <String, dynamic>{'page': page, 'limit': limit},
      parse: GuestParkingRequestsResponse.parse,
    );
  }

  @override
  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id) {
    return _service.get<GuestParkingRequestDetails>(
      ApiEndPoints.parkingRequest(id),
      parse: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid parking request details.');
        }
        return GuestParkingRequestDetails.fromJson(
          Map<String, dynamic>.from(json),
        );
      },
    );
  }

  @override
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  }) {
    return _service.get<AvailableSlotsResponse>(
      ApiEndPoints.parkingAvailableSlots,
      query: <String, dynamic>{
        'page': page,
        'limit': limit,
        ...query.toQueryParameters(),
      },
      parse: AvailableSlotsResponse.parse,
    );
  }

  @override
  Future<GuestParkingRequestSummary> selectParkingSlot({
    required int slotId,
    int? requestId,
    required String idempotencyKey,
  }) {
    return _service.post<GuestParkingRequestSummary>(
      ApiEndPoints.parkingSlot,
      data: <String, dynamic>{
        'slot_id': slotId,
        if (requestId != null) 'request_id': requestId,
      },
      options: _idempotencyOptions(idempotencyKey),
      parse: _requestParser,
    );
  }

  @override
  Future<ApiBinaryResponse> getParkingReceipt(int requestId) {
    return _service.getBytes(ApiEndPoints.parkingRequestReceipt(requestId));
  }

  @override
  Future<GuestParkingRequestSummary> cancelParkingRequest(
    int requestId, {
    String? reason,
  }) {
    final trimmed = reason?.trim() ?? '';
    return _service.post<GuestParkingRequestSummary>(
      ApiEndPoints.parkingRequestCancel(requestId),
      data: <String, dynamic>{if (trimmed.isNotEmpty) 'reason': trimmed},
      parse: _requestParser,
    );
  }

  static Options? _idempotencyOptions(String? key) {
    if (key == null || key.trim().isEmpty) return null;
    return Options(headers: <String, dynamic>{'Idempotency-Key': key.trim()});
  }


  static GuestParkingRequestSummary _requestParser(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid parking request response.');
    }
    return GuestParkingRequestSummary.fromJson(Map<String, dynamic>.from(json));
  }


  

  
@override
Future<ParkingSlotRequest> submitSlotRequest(
  ParkingSlotRequest request,
) {
  String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  return _service.post<ParkingSlotRequest>(
    ApiEndPoints.parkingSlotRentals,
    data: <String, dynamic>{
      'note': request.note,
      'start_date': formatDate(request.startDate),
      'duration_months': request.durationMonths,
    },
    parse: (json) {
      if (json is! Map) {
        throw const FormatException(
          'Invalid parking rental response.',
        );
      }

      return ParkingSlotRequest.fromJson(
        Map<String, dynamic>.from(json),
      );
    },
  );
}

@override
  Future<ParkingSlotRequestsResponse> getRentalParking() {
    return _service.get<ParkingSlotRequestsResponse>(
      ApiEndPoints.parkingSlotRentals,
      parse: ParkingSlotRequestsResponse.parse,
    );
  }


}
