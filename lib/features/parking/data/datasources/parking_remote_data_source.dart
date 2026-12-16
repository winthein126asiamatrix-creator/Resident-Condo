import '../../../../core/network/api_end_points.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/parking_vehicle_type.dart';

/// Reads the resident's parking data from the backend.
///
/// The API implementation goes through the shared [DioApiService], so
/// authentication, token refresh, logging, timeouts and error translation are
/// exactly the same as every other feature.
abstract interface class ParkingRemoteDataSource {
  Future<MyParkingResponse> getMyParking();

  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  });

  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id);

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request,
  );

  Future<ParkingVehicleTypesResponse> getVehicleTypes();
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
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request,
  ) {
    return _service.post<VisitorRegistrationResponse>(
      ApiEndPoints.parkingVisitors,
      data: request.toJson(),
      parse: VisitorRegistrationResponse.parse,
    );
  }

  @override
  Future<ParkingVehicleTypesResponse> getVehicleTypes() {
    return _service.get<ParkingVehicleTypesResponse>(
      ApiEndPoints.parkingVehicleTypes,
      parse: ParkingVehicleTypesResponse.parse,
    );
  }
}
