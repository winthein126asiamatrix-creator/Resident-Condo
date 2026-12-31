import '../../domain/entities/complaint.dart';
import '../../domain/repositories/complaint_repository.dart';
import '../datasources/complaint_local_data_source.dart';
import '../datasources/complaint_remote_data_source.dart';

class ComplaintRepositoryImpl implements ComplaintRepository {
  const ComplaintRepositoryImpl(this.remoteDataSource, this.localDataSource);

  final ComplaintRemoteDataSource remoteDataSource;
  final ComplaintLocalDataSource localDataSource;

  /// How long a cached detail may be served without asking the network.
  ///
  /// List fetches refresh the matching detail entries, so this only matters
  /// when a detail is opened without a recent list load.
  static const Duration _detailCacheTtl = Duration(minutes: 5);

  @override
  Future<List<ComplaintCategoryOption>> getCategories({
    bool forceRefresh = false,
  }) async {
    final cached = await localDataSource.readCategories();
    if (!forceRefresh && cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      final remote = await remoteDataSource.getCategories();
      if (remote.isNotEmpty) {
        await localDataSource.saveCategories(remote);
        return remote;
      }
      return cached ?? remote;
    } catch (_) {
      if (cached != null && cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<List<ComplaintCategoryOption>?> getCachedCategories() =>
      localDataSource.readCategories();

  @override
  Future<ComplaintPageResult?> getCachedComplaints(String accountKey) =>
      localDataSource.readComplaints(accountKey);

  @override
  Future<Complaint?> getCachedComplaint(String accountKey, int id) =>
      localDataSource.readComplaint(accountKey, id);

  @override
  Future<ComplaintPageResult> getComplaints({
    required String accountKey,
    int page = 1,
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    final cached = page == 1
        ? await localDataSource.readComplaints(accountKey)
        : null;
    if (!forceRefresh && cached != null && cached.items.isNotEmpty) {
      return cached;
    }
    try {
      final remote = await remoteDataSource.getComplaints(
        page: page,
        limit: limit,
      );
      if (page == 1) {
        await localDataSource.saveComplaints(accountKey, remote);
        await _syncDetailCache(accountKey, remote.items);
      }
      return remote;
    } catch (_) {
      if (cached != null && cached.items.isNotEmpty) return cached;
      rethrow;
    }
  }

  @override
  Future<Complaint> getComplaint(
    String accountKey,
    int id, {
    bool forceRefresh = false,
  }) async {
    final cached = await localDataSource.readComplaintEntry(accountKey, id);
    final cachedComplaint = cached?.complaint;
    final isFresh =
        cached != null &&
        DateTime.now().difference(cached.updatedAt) <= _detailCacheTtl;
    if (!forceRefresh && isFresh) return cachedComplaint!;
    try {
      final remote = await remoteDataSource.getComplaint(id);
      await localDataSource.saveComplaint(accountKey, remote);
      return remote;
    } catch (_) {
      // A failed refresh must never destroy a usable cached detail.
      if (cachedComplaint != null) return cachedComplaint;
      rethrow;
    }
  }

  @override
  Future<Complaint> createComplaint({
    required String accountKey,
    required String subject,
    required String description,
    required String categoryCode,
    String? location,
    required String idempotencyKey,
  }) async {
    final created = await remoteDataSource.createComplaint(
      subject: subject,
      description: description,
      categoryCode: categoryCode,
      location: location,
      idempotencyKey: idempotencyKey,
    );
    await localDataSource.saveComplaint(accountKey, created);
    await localDataSource.invalidateComplaints(accountKey);
    return created;
  }

  @override
  Future<Complaint> withdrawComplaint({
    required String accountKey,
    required int id,
    required String idempotencyKey,
  }) async {
    final updated = await remoteDataSource.withdrawComplaint(
      id: id,
      idempotencyKey: idempotencyKey,
    );
    await localDataSource.saveComplaint(accountKey, updated);
    await localDataSource.invalidateComplaints(accountKey);
    return updated;
  }

  @override
  Future<ComplaintCommentResult> addComment({
    required String accountKey,
    required int id,
    required String message,
    required String idempotencyKey,
  }) async {
    final result = await remoteDataSource.addComment(
      id: id,
      message: message,
      idempotencyKey: idempotencyKey,
    );

    // Append the returned comment to a cached detail without a second GET.
    final cachedDetail = await localDataSource.readComplaint(accountKey, id);
    if (cachedDetail != null) {
      final alreadyPresent = cachedDetail.comments.any(
        (comment) => comment.id == result.comment.id && comment.id != 0,
      );
      await localDataSource.saveComplaint(
        accountKey,
        cachedDetail.copyWith(
          updatedAt: result.complaintUpdatedAt,
          comments: alreadyPresent
              ? cachedDetail.comments
              : <ComplaintComment>[...cachedDetail.comments, result.comment],
        ),
      );
    }

    // Keep a cached list snapshot's "last updated" in step with the server.
    final cachedPage = await localDataSource.readComplaints(accountKey);
    if (cachedPage != null) {
      final index = cachedPage.items.indexWhere((item) => item.id == id);
      if (index != -1) {
        final updatedItems = List<Complaint>.of(cachedPage.items);
        updatedItems[index] = updatedItems[index].copyWith(
          updatedAt: result.complaintUpdatedAt,
        );
        await localDataSource.saveComplaints(
          accountKey,
          ComplaintPageResult(
            items: updatedItems,
            page: cachedPage.page,
            limit: cachedPage.limit,
            total: cachedPage.total,
            summary: cachedPage.summary,
            hasMoreOverride: cachedPage.hasMore,
          ),
        );
      }
    }

    return result;
  }

  /// Brings already-cached detail entries up to date with a fresh list page.
  ///
  /// The list response is lean, so entries that are not cached are left alone
  /// and the next detail open fetches the authoritative full record.
  Future<void> _syncDetailCache(
    String accountKey,
    List<Complaint> items,
  ) async {
    for (final item in items) {
      final cached = await localDataSource.readComplaint(accountKey, item.id);
      if (cached == null) continue;
      await localDataSource.saveComplaint(
        accountKey,
        _mergeListIntoDetail(cached, item),
      );
    }
  }

  /// Overlays a list snapshot on a cached detail without erasing detail data.
  Complaint _mergeListIntoDetail(Complaint detail, Complaint list) {
    return detail.copyWith(
      status: list.status,
      updatedAt: _preferText(list.updatedAt, detail.updatedAt),
      canWithdraw: list.canWithdraw,
      assignedTo: list.assignedTo ?? detail.assignedTo,
      resolution: list.resolution ?? detail.resolution,
      subject: _preferText(list.subject, detail.subject),
      reference: _preferText(list.reference, detail.reference),
      location: _preferText(list.location, detail.location),
      categoryCode: _preferText(list.categoryCode, detail.categoryCode),
      categoryLabel: _preferText(list.categoryLabel, detail.categoryLabel),
      createdAt: _preferText(list.createdAt, detail.createdAt),
    );
  }

  String _preferText(String value, String fallback) =>
      value.trim().isEmpty ? fallback : value;
}
