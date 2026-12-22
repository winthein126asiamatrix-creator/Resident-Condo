import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/network/dio_api_service.dart';
import '../entities/parking_visitor.dart';
import '../entities/visitor_registration.dart';

/// Visitor record operations, all keyed by **Visitor ID**.
abstract interface class ParkingVisitorRepository {
  Future<VisitorListResponse> getVisitors({
    required int page,
    required int limit,
  });

  Future<VisitorDetail> getVisitor(int id);

  Future<VisitorRegistrationResponse> registerVisitor(
    VisitorRegistrationRequest request, {
    String? idempotencyKey,
  });

  Future<AvailableSlotsResponse> getAvailableSlots({
    required int page,
    required int limit,
    required SlotQuery query,
  });

  Future<VisitorSummary> cancelVisitor(int id);

  Future<ApiBinaryResponse> getVisitorPass(int id);
}
