import '../../../../core/network/api_end_points.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/my_parking.dart';

/// Reads the resident's parking allocations from the backend.
///
/// The API implementation goes through the shared [DioApiService], so
/// authentication, token refresh, logging, timeouts and error translation are
/// exactly the same as every other feature.
abstract interface class ParkingRemoteDataSource {
  Future<MyParkingResponse> getMyParking();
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
}
