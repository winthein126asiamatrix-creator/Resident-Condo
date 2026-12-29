import '../entities/facility.dart';
import '../entities/facility_availability.dart';

/// Outcome of re-fetching the reservations this app already knows about.
///
/// The Facilities API has no reservation list endpoint, so the app can only
/// refresh known reservation ids through `GET /facility-reservations/{id}`.
/// [warning] is set when at least one refresh failed while its cached copy was
/// kept on screen.
class FacilityReservationRefreshResult {
  const FacilityReservationRefreshResult({
    required this.reservations,
    this.warning,
  });

  final List<FacilityReservation> reservations;
  final String? warning;
}

abstract interface class FacilityRepository {
  Future<List<Facility>> getFacilities();

  Future<List<Facility>?> getCachedFacilities();

  Future<Facility> getFacility(String id);

  /// Reservations known to this app from the API (cached account snapshot).
  Future<List<FacilityReservation>> getReservations();

  Future<List<FacilityReservation>?> getCachedReservations();

  /// Re-fetches each known reservation through the detail endpoint.
  Future<FacilityReservationRefreshResult> refreshReservations();

  Future<FacilityReservation> getReservation(String id);

  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    required String date,
    required int guestCount,
  });

  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  });

  Future<FacilityReservation> cancelReservation(
    FacilityReservation reservation,
  );
}
