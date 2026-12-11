import '../entities/parking.dart';

abstract interface class ParkingRepository {
  Future<List<ParkingSlot>> getMySlots();

  Future<List<ResidentVehicle>> getMyVehicles();

  Future<List<VisitorParkingRequest>> getVisitorRequests();

  Future<VisitorParkingRequest> registerVisitorParking(
    VisitorParkingRequest request,
  );

  Future<VisitorParkingRequest> cancelVisitorParking(
    VisitorParkingRequest request,
  );
}
