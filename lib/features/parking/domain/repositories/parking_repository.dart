import '../../../../core/network/dio_api_service.dart';
import '../entities/guest_parking_request.dart';
import '../entities/guest_parking_reservation.dart';
import '../entities/my_parking.dart';
import '../entities/parking.dart';
import '../entities/parking_slot.dart';
import '../entities/parking_visitor.dart';
import '../entities/parking_vehicle_type.dart';

abstract interface class ParkingRepository {
  /// The resident's parking allocations from `GET /parking/my`.
  Future<MyParkingResponse> getMyParking();

  /// Registers a visitor through `POST /parking/visitors`.
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  });

  /// Vehicle type catalogue from `GET /parking/vehicle-types`.
  Future<ParkingVehicleTypesResponse> getVehicleTypes();

  /// Guest parking requests for the resident's unit, paginated.
  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  });

  /// One guest parking request, fetched from the backend so another
  /// resident's request can never be read.
  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id);

  /// Free visitor slots for the pending request, paginated.
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  });

  /// Selects or changes a slot (`slot_id` is the API integer id).
  Future<GuestParkingRequestSummary> selectParkingSlot({
    required int slotId,
    int? requestId,
    required String idempotencyKey,
  });

  /// Fee receipt PDF for a request, by **Request ID**.
  Future<ApiBinaryResponse> getParkingReceipt(int requestId);

  /// Cancels a parking request by **Request ID**
  /// (`POST /parking/requests/{id}/cancel`).
  Future<GuestParkingRequestSummary> cancelParkingRequest(
    int requestId, {
    String? reason,
  });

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

   Future<ParkingSlotRequestsResponse> getRentalParking();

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
