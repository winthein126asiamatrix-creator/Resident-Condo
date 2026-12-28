import '../entities/facility.dart';
import '../entities/facility_availability.dart';
import '../repositories/facility_repository.dart';

class FacilityUseCases {
  const FacilityUseCases(this.repository);

  final FacilityRepository repository;

  Future<List<Facility>> getFacilities() {
    return repository.getFacilities();
  }

  Future<Facility?> getFacility(String id) {
    return repository.getFacility(id);
  }

  Future<List<FacilityReservation>> getReservations() {
    return repository.getReservations();
  }

  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    String? date,
    int? guestCount,
  }) {
    return repository.getAvailability(
      facilityId,
      date: date,
      guestCount: guestCount,
    );
  }

  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  }) {
    return repository.createReservation(
      request,
      idempotencyKey: idempotencyKey,
    );
  }
}
