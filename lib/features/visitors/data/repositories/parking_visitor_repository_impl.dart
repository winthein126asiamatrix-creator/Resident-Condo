import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/parking_visitor.dart';
import '../../domain/entities/visitor_registration.dart';
import '../../domain/repositories/parking_visitor_repository.dart';
import '../datasources/parking_visitor_remote_data_source.dart';

class ParkingVisitorRepositoryImpl implements ParkingVisitorRepository {
  const ParkingVisitorRepositoryImpl(this.remoteDataSource);

  final ParkingVisitorRemoteDataSource remoteDataSource;

  @override
  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  }) => remoteDataSource.getVisitors(page: page, limit: limit);

  @override
  Future<VisitorDetail> getVisitor(int id) =>
      remoteDataSource.getVisitor(id);

  @override
  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) => remoteDataSource.registerVisitor(
    request,
    idempotencyKey: idempotencyKey,
  );

  @override
  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  }) => remoteDataSource.getAvailableSlots(
    page: page,
    limit: limit,
    query: query,
  );

  @override
  Future<VisitorSummary> cancelVisitor(int id) =>
      remoteDataSource.cancelVisitor(id);

  @override
  Future<ApiBinaryResponse> getVisitorPass(int id) =>
      remoteDataSource.getVisitorPass(id);
}
