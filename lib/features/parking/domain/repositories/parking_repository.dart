import '../entities/guest_parking_reservation.dart';
import '../entities/my_parking.dart';
import '../entities/parking.dart';

abstract interface class ParkingRepository {
  /// The resident's parking allocations from `GET /parking/my`.
  Future<MyParkingResponse> getMyParking();

  Future<List<ParkingSpace>> getSpaces();

  Future<ParkingSpace?> getMySpace();

  Future<List<ParkingEvent>> getEvents();

  /// Guest Vehicle Parking reservations (instant reservations, no approval
  /// workflow).
  Future<List<GuestParkingReservation>> getGuestParkingReservations();

  /// Additional Parking Requests (separate workflow with management
  /// approval).
  Future<List<ParkingSlotRequest>> getSlotRequests();

  Future<ParkingSlotRequest> submitSlotRequest(ParkingSlotRequest request);

  /// Availability of every space for the half-open range `[start, end)`.
  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  });

  /// Creates a guest parking reservation after re-checking that the selected
  /// spot is still available for the requested range.
  Future<GuestParkingReservation> createGuestParkingReservation(
    GuestParkingReservation request,
  );

  /// Cancels a reservation that has not been checked in yet.
  Future<GuestParkingReservation?> cancelGuestParkingReservation(String id);

  Future<ParkingSpace> updateVehicle(
    ParkingSpace space,
    String vehicle,
    String plate,
  );
}
