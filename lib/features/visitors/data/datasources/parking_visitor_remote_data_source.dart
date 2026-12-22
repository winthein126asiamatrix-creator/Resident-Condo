import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/network/api_end_points.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/visitor_registration.dart';

/// Visitor record APIs owned by the Visitor feature.
///
/// Every method here takes a **Visitor ID** - the id returned by
/// `GET /parking/visitors` - never the parking Request ID.
abstract interface class ParkingVisitorRemoteDataSource {
  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  });

  Future<VisitorDetail> getVisitor(int id);

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  });

  /// Free visitor slots for the requested window.
  ///
  /// Uses the same `/parking/available-slots` contract as Parking, but through
  /// the Visitors data source: the Visitor feature never imports Parking.
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  });

  Future<VisitorSummary> cancelVisitor(int id);

  Future<ApiBinaryResponse> getVisitorPass(int id);
}

class ApiParkingVisitorRemoteDataSource
    implements ParkingVisitorRemoteDataSource {
  const ApiParkingVisitorRemoteDataSource(this._service);

  final DioApiService _service;

  @override
  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  }) {
    return _service.get<VisitorListResponse>(
      ApiEndPoints.parkingVisitors,
      query: <String, dynamic>{'page': page, 'limit': limit},
      parse: VisitorListResponse.parse,
    );
  }

  @override
  Future<VisitorDetail> getVisitor(int id) {
    return _service.get<VisitorDetail>(
      ApiEndPoints.parkingVisitor(id),
      parse: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid visitor details.');
        }
        return VisitorDetail.fromJson(Map<String, dynamic>.from(json));
      },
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
      options: DioApiService.idempotencyOptions(idempotencyKey),
      parse: VisitorRegistrationResponse.parse,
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
  Future<VisitorSummary> cancelVisitor(int id) {
    return _service.post<VisitorSummary>(
      ApiEndPoints.parkingVisitorCancel(id),
      data: const <String, dynamic>{},
      parse: (json) {
        if (json is! Map) {
          throw const FormatException('Invalid visitor response.');
        }
        return VisitorSummary.fromJson(Map<String, dynamic>.from(json));
      },
    );
  }

  @override
  Future<ApiBinaryResponse> getVisitorPass(int id) {
    return _service.getBytes(ApiEndPoints.parkingVisitorPass(id));
  }
}
