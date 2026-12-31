import '../entities/complaint.dart';
import '../repositories/complaint_repository.dart';

class ComplaintUseCases {
  const ComplaintUseCases(this.repository);

  final ComplaintRepository repository;

  Future<List<ComplaintCategoryOption>> getCategories({
    bool forceRefresh = false,
  }) {
    return repository.getCategories(forceRefresh: forceRefresh);
  }

  Future<List<ComplaintCategoryOption>?> getCachedCategories() =>
      repository.getCachedCategories();

  Future<ComplaintPageResult?> getCachedComplaints(String accountKey) =>
      repository.getCachedComplaints(accountKey);

  Future<Complaint?> getCachedComplaint(String accountKey, int id) =>
      repository.getCachedComplaint(accountKey, id);

  Future<ComplaintPageResult> getComplaints({
    required String accountKey,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) {
    return repository.getComplaints(
      accountKey: accountKey,
      page: page,
      limit: limit,
      forceRefresh: forceRefresh,
    );
  }

  Future<Complaint> getComplaint(
    String accountKey,
    int id, {
    bool forceRefresh = false,
  }) {
    return repository.getComplaint(accountKey, id, forceRefresh: forceRefresh);
  }

  Future<Complaint> createComplaint({
    required String accountKey,
    required String subject,
    required String description,
    required String categoryCode,
    String? location,
    required String idempotencyKey,
  }) {
    return repository.createComplaint(
      accountKey: accountKey,
      subject: subject,
      description: description,
      categoryCode: categoryCode,
      location: location,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<Complaint> withdrawComplaint({
    required String accountKey,
    required int id,
    required String idempotencyKey,
  }) {
    return repository.withdrawComplaint(
      accountKey: accountKey,
      id: id,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<ComplaintCommentResult> addComment({
    required String accountKey,
    required int id,
    required String message,
    required String idempotencyKey,
  }) {
    return repository.addComment(
      accountKey: accountKey,
      id: id,
      message: message,
      idempotencyKey: idempotencyKey,
    );
  }
}
