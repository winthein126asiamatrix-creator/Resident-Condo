import '../entities/condo_service.dart';
import '../repositories/condo_service_repository.dart';

class CondoServiceUseCases {
  const CondoServiceUseCases(this.repository);

  final CondoServiceRepository repository;

  Future<List<CondoService>> getServices({int page = 1}) =>
      repository.getServices(page: page);

  Future<List<CondoService>?> getCachedServices() =>
      repository.getCachedServices();

  Future<ServiceUnavailablePeriods> getUnavailablePeriods(String id) =>
      repository.getUnavailablePeriods(id);

  Future<ServiceRequestPageResult> getRequests({
    required String status,
    int page = 1,
  }) => repository.getRequests(status: status, page: page);

  Future<ServiceRequestPageResult?> getCachedRequests({
    required String status,
  }) => repository.getCachedRequests(status: status);

  Future<ServiceRequest> createRequest(ServiceRequest request) =>
      repository.createRequest(request);

  Future<ServiceRequest> updateStatus(
    ServiceRequest request,
    ServiceRequestStatus status,
  ) => repository.updateStatus(request, status);

  Future<ServiceRequest> cancelRequest(ServiceRequest request) =>
      repository.cancelRequest(request);

  Future<ServiceRequest> rateRequest(
    ServiceRequest request,
    int rating,
    String feedback,
  ) => repository.rateRequest(request, rating, feedback);
}
