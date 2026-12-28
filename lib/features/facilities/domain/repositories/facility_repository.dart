import '../entities/facility.dart';
import '../entities/facility_availability.dart';

abstract interface class FacilityRepository {
  Future<List<Facility>> getFacilities();

  Future<Facility?> getFacility(String id);

  Future<List<FacilityReservation>> getReservations();

  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    String? date,
    int? guestCount,
  });

  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  });
}
