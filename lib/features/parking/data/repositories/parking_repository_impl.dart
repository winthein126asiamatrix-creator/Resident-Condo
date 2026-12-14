import '../../domain/entities/parking.dart';
import '../../domain/repositories/parking_repository.dart';
import '../datasources/parking_local_data_source.dart';

class ParkingRepositoryImpl implements ParkingRepository {
  const ParkingRepositoryImpl(this.localDataSource);

  final ParkingLocalDataSource localDataSource;

  @override
  Future<List<ParkingSlot>> getMySlots() => localDataSource.getMySlots();

  @override
  Future<List<ResidentVehicle>> getMyVehicles() =>
      localDataSource.getMyVehicles();

  @override
  Future<List<VisitorParkingRequest>> getVisitorRequests() =>
      localDataSource.getVisitorRequests();

  @override
  Future<List<ParkingSlotRequest>> getSlotRequests() =>
      localDataSource.getSlotRequests();

  @override
  Future<ParkingSlotRequest> submitSlotRequest(ParkingSlotRequest request) =>
      localDataSource.submitSlotRequest(request);

  @override
  Future<VisitorParkingRequest> registerVisitorParking(
    VisitorParkingRequest request,
  ) => localDataSource.registerVisitorParking(request);

  @override
  Future<VisitorParkingRequest> cancelVisitorParking(
    VisitorParkingRequest request,
  ) => localDataSource.cancelVisitorParking(request);
}
