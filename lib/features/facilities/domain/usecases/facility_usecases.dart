import '../entities/facility.dart';
import '../entities/facility_availability.dart';
import '../repositories/facility_repository.dart';

class FacilityUseCases {
  const FacilityUseCases(this.repository);

  final FacilityRepository repository;

  Future<List<Facility>> getFacilities() {
    return repository.getFacilities();
  }

  Future<List<Facility>?> getCachedFacilities() {
    return repository.getCachedFacilities();
  }

  Future<Facility> getFacility(String id) {
    return repository.getFacility(id);
  }

  Future<List<FacilityReservation>> getReservations() {
    return repository.getReservations();
  }

  Future<List<FacilityReservation>?> getCachedReservations() {
    return repository.getCachedReservations();
  }

  Future<FacilityReservationRefreshResult> refreshReservations() {
    return repository.refreshReservations();
  }

  Future<FacilityReservation> getReservation(String id) {
    return repository.getReservation(id);
  }

  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    required String date,
    required int guestCount,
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

  Future<FacilityReservation> cancelReservation(
    FacilityReservation reservation,
  ) {
    return repository.cancelReservation(reservation);
  }
}
