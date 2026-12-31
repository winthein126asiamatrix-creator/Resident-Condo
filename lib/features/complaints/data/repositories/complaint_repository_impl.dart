import '../../domain/entities/complaint.dart';
import '../../domain/repositories/complaint_repository.dart';
import '../datasources/complaint_local_data_source.dart';
import '../datasources/complaint_remote_data_source.dart';

class ComplaintRepositoryImpl implements ComplaintRepository {
  const ComplaintRepositoryImpl(this.remoteDataSource, this.localDataSource);

  final ComplaintRemoteDataSource remoteDataSource;
  final ComplaintLocalDataSource localDataSource;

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
      // Never overwrite a valid cached catalog with an empty response.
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
  Future<List<Complaint>> getComplaints() => localDataSource.getComplaints();

  @override
  Future<Complaint?> getComplaint(String id) =>
      localDataSource.getComplaint(id);

  @override
  Future<Complaint> fileComplaint(Complaint complaint) =>
      localDataSource.fileComplaint(complaint);

  @override
  Future<Complaint> withdrawComplaint(Complaint complaint) =>
      localDataSource.withdrawComplaint(complaint);

  @override
  Future<Complaint> addComment(Complaint complaint, ComplaintComment comment) =>
      localDataSource.addComment(complaint, comment);
}
