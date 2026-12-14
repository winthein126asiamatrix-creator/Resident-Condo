import '../entities/parking.dart';
import '../repositories/parking_repository.dart';

class ParkingUseCases {
  const ParkingUseCases(this.repository);

  final ParkingRepository repository;

  Future<List<ParkingSlot>> getMySlots() => repository.getMySlots();

  Future<List<ResidentVehicle>> getMyVehicles() => repository.getMyVehicles();

  Future<List<VisitorParkingRequest>> getVisitorRequests() =>
      repository.getVisitorRequests();

  Future<List<ParkingSlotRequest>> getSlotRequests() =>
      repository.getSlotRequests();

  Future<ParkingSlotRequest> submitSlotRequest(ParkingSlotRequest request) =>
      repository.submitSlotRequest(request);

  Future<VisitorParkingRequest> registerVisitorParking(
    VisitorParkingRequest request,
  ) => repository.registerVisitorParking(request);

  Future<VisitorParkingRequest> cancelVisitorParking(
    VisitorParkingRequest request,
  ) => repository.cancelVisitorParking(request);
}
