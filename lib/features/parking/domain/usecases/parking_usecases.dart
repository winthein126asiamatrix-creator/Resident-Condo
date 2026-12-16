import '../entities/guest_parking_request.dart';
import '../entities/guest_parking_reservation.dart';
import '../entities/my_parking.dart';
import '../entities/parking.dart';
import '../entities/parking_visitor.dart';
import '../entities/parking_vehicle_type.dart';
import '../repositories/parking_repository.dart';

class ParkingUseCases {
  const ParkingUseCases(this.repository);

  final ParkingRepository repository;

  Future<MyParkingResponse> getMyParking() => repository.getMyParking();

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request,
  ) => repository.registerVisitor(request);

  Future<ParkingVehicleTypesResponse> getVehicleTypes() =>
      repository.getVehicleTypes();

  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  }) => repository.getGuestParkingRequests(page: page, limit: limit);

  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id) =>
      repository.getGuestParkingRequestDetails(id);

  Future<List<ParkingSpace>> getSpaces() => repository.getSpaces();

  Future<ParkingSpace?> getMySpace() => repository.getMySpace();

  Future<List<ParkingEvent>> getEvents() => repository.getEvents();

  Future<List<GuestParkingReservation>> getGuestParkingReservations() =>
      repository.getGuestParkingReservations();

  Future<List<ParkingSlotRequest>> getSlotRequests() =>
      repository.getSlotRequests();

  Future<ParkingSlotRequest> submitSlotRequest(ParkingSlotRequest request) =>
      repository.submitSlotRequest(request);

  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  }) => repository.getAvailabilityForRange(start: start, end: end);

  Future<GuestParkingReservation> createGuestParkingReservation(
    GuestParkingReservation request,
  ) => repository.createGuestParkingReservation(request);

  Future<GuestParkingReservation?> cancelGuestParkingReservation(String id) =>
      repository.cancelGuestParkingReservation(id);

  Future<ParkingSpace> updateVehicle(
    ParkingSpace space,
    String vehicle,
    String plate,
  ) => repository.updateVehicle(space, vehicle, plate);
}
