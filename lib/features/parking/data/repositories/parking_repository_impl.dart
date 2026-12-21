import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/parking_vehicle_type.dart';
import '../../domain/repositories/parking_repository.dart';
import '../datasources/parking_local_data_source.dart';
import '../datasources/parking_remote_data_source.dart';

class ParkingRepositoryImpl implements ParkingRepository {
  const ParkingRepositoryImpl(this.localDataSource, this.remoteDataSource);

  final ParkingLocalDataSource localDataSource;
  final ParkingRemoteDataSource remoteDataSource;

  @override
  Future<MyParkingResponse> getMyParking() => remoteDataSource.getMyParking();

  @override
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) =>
      remoteDataSource.registerVisitor(request, idempotencyKey: idempotencyKey);

  @override
  Future<ParkingVehicleTypesResponse> getVehicleTypes() =>
      remoteDataSource.getVehicleTypes();

  @override
  Future<GuestParkingRequestsResponse> getGuestParkingRequests({
    required int page,
    required int limit,
  }) => remoteDataSource.getGuestParkingRequests(page: page, limit: limit);

  @override
  Future<GuestParkingRequestDetails> getGuestParkingRequestDetails(int id) =>
      remoteDataSource.getGuestParkingRequestDetails(id);

  @override
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  }) => remoteDataSource.getAvailableSlots(page: page, limit: limit, query: query);

  @override
  Future<GuestParkingRequestSummary> selectParkingSlot({
    required int slotId,
    int? requestId,
    required String idempotencyKey,
  }) => remoteDataSource.selectParkingSlot(
    slotId: slotId,
    requestId: requestId,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<ApiBinaryResponse> getParkingReceipt(int requestId) =>
      remoteDataSource.getParkingReceipt(requestId);

  @override
  Future<ParkingSlotRequest> submitSlotRequest(ParkingSlotRequest request) =>
      remoteDataSource.submitSlotRequest(request);

  @override
  Future<ParkingSlotRequestsResponse> getRentalParking() => remoteDataSource.getRentalParking();

  @override
  Future<GuestParkingRequestSummary> cancelParkingRequest(
    int requestId, {
    String? reason,
  }) => remoteDataSource.cancelParkingRequest(requestId, reason: reason);



  @override
  Future<List<ParkingSpace>> getSpaces() => localDataSource.getSpaces();

  @override
  Future<ParkingSpace?> getMySpace() => localDataSource.getMySpace();

  @override
  Future<List<ParkingEvent>> getEvents() => localDataSource.getEvents();

  @override
  Future<List<GuestParkingReservation>> getGuestParkingReservations() =>
      localDataSource.getGuestParkingReservations();

  @override
  Future<List<ParkingSlotRequest>> getSlotRequests() =>
      localDataSource.getSlotRequests();

  

  @override
  Future<List<ParkingAvailabilityEntry>> getAvailabilityForRange({
    required DateTime start,
    required DateTime end,
  }) => localDataSource.getAvailabilityForRange(start: start, end: end);

  @override
  Future<GuestParkingReservation> createGuestParkingReservation(
    GuestParkingReservation request,
  ) => localDataSource.createGuestParkingReservation(request);

  @override
  Future<GuestParkingReservation?> cancelGuestParkingReservation(String id) =>
      localDataSource.cancelGuestParkingReservation(id);

  @override
  Future<ParkingSpace> updateVehicle(
    ParkingSpace space,
    String vehicle,
    String plate,
  ) => localDataSource.updateVehicle(space, vehicle, plate);


}
