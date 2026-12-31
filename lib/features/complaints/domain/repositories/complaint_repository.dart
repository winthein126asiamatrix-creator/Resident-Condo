import '../entities/complaint.dart';

abstract interface class ComplaintRepository {
  Future<List<ComplaintCategoryOption>> getCategories({
    bool forceRefresh = false,
  });

  Future<List<ComplaintCategoryOption>?> getCachedCategories();

  Future<ComplaintPageResult?> getCachedComplaints(String accountKey);

  Future<Complaint?> getCachedComplaint(String accountKey, int id);

  Future<ComplaintPageResult> getComplaints({
    required String accountKey,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  });

  Future<Complaint> getComplaint(
    String accountKey,
    int id, {
    bool forceRefresh = false,
  });

  Future<Complaint> createComplaint({
    required String accountKey,
    required String subject,
    required String description,
    required String categoryCode,
    String? location,
    required String idempotencyKey,
  });

  Future<Complaint> withdrawComplaint({
    required String accountKey,
    required int id,
    required String idempotencyKey,
  });

  Future<ComplaintCommentResult> addComment({
    required String accountKey,
    required int id,
    required String message,
    required String idempotencyKey,
  });
}
