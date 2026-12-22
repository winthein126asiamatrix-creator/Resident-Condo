import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/network/dio_api_service.dart';
import '../entities/parking_visitor.dart';
import '../entities/visitor_registration.dart';
import '../repositories/parking_visitor_repository.dart';

class ParkingVisitorUseCases {
  const ParkingVisitorUseCases(this.repository);

  final ParkingVisitorRepository repository;

  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  }) => repository.getVisitors(page: page, limit: limit);

  Future<VisitorDetail> getVisitor(int id) => repository.getVisitor(id);

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  }) => repository.registerVisitor(request, idempotencyKey: idempotencyKey);

  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  }) => repository.getAvailableSlots(page: page, limit: limit, query: query);

  Future<VisitorSummary> cancelVisitor(int id) => repository.cancelVisitor(id);

  Future<ApiBinaryResponse> getVisitorPass(int id) =>
      repository.getVisitorPass(id);
}
