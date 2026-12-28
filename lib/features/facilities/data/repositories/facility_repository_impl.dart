import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';
import '../../domain/repositories/facility_repository.dart';
import '../datasources/facility_local_data_source.dart';
import '../datasources/facility_remote_data_source.dart';

class FacilityRepositoryImpl implements FacilityRepository {
  const FacilityRepositoryImpl(this.localDataSource, this.remoteDataSource);

  final FacilityLocalDataSource localDataSource;
  final FacilityRemoteDataSource remoteDataSource;

  @override
  Future<List<Facility>> getFacilities() async {
    final facilities = await localDataSource.getFacilities();
    return List<Facility>.of(facilities);
  }

  @override
  Future<Facility?> getFacility(String id) {
    return localDataSource.getFacility(id);
  }

  @override
  Future<List<FacilityReservation>> getReservations() async {
    final reservations = await localDataSource.getReservations();
    return List<FacilityReservation>.of(reservations);
  }

  @override
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    String? date,
    int? guestCount,
  }) {
    return remoteDataSource.getAvailability(
      facilityId,
      date: date,
      guestCount: guestCount,
    );
  }

  @override
  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  }) {
    return remoteDataSource.createReservation(
      request,
      idempotencyKey: idempotencyKey,
    );
  }
}
