import 'dart:convert';

import '../../../../core/cache/api_cache_store.dart';
import '../../domain/entities/complaint.dart';

class ComplaintLocalDataSource {
  const ComplaintLocalDataSource(this._cache);

  final ApiCacheStore _cache;

  static const String _categoriesKey = 'complaints:categories';

  String _listKey(String accountKey) => 'complaints:$accountKey:list';

  String _detailKey(String accountKey, int id) =>
      'complaints:$accountKey:detail:$id';

  Future<List<ComplaintCategoryOption>?> readCategories() async {
    final entry = await _cache.read(_categoriesKey);
    if (entry == null) return null;
    final decoded = _decode(entry.payloadJson);
    if (decoded is! List) return null;
    return decoded
        .whereType<Map>()
        .map(
          (item) =>
              ComplaintCategoryOption.fromJson(Map<String, dynamic>.from(item)),
        )
        // A cached snapshot must not revive inactive or codeless categories.
        .where((option) => option.isActive && option.code.isNotEmpty)
        .toList();
  }

  Future<void> saveCategories(List<ComplaintCategoryOption> categories) async {
    if (categories.isEmpty) return;
    await _cache.save(
      key: _categoriesKey,
      payload: categories.map((option) => option.toJson()).toList(),
    );
  }

  Future<ComplaintPageResult?> readComplaints(String accountKey) async {
    final entry = await _cache.read(_listKey(accountKey));
    if (entry == null) return null;
    return ComplaintPageResult.fromJson(_decode(entry.payloadJson));
  }

  Future<void> saveComplaints(
    String accountKey,
    ComplaintPageResult result,
  ) async {
    await _cache.save(
      key: _listKey(accountKey),
      accountKey: accountKey,
      payload: result.toJson(),
    );
  }

  Future<Complaint?> readComplaint(String accountKey, int id) async {
    final entry = await readComplaintEntry(accountKey, id);
    return entry?.complaint;
  }

  /// Reads a cached complaint together with the time it was stored.
  Future<({Complaint complaint, DateTime updatedAt})?> readComplaintEntry(
    String accountKey,
    int id,
  ) async {
    final entry = await _cache.read(_detailKey(accountKey, id));
    if (entry == null || entry.accountKey != accountKey) return null;
    final decoded = _decode(entry.payloadJson);
    if (decoded is! Map) return null;
    return (
      complaint: Complaint.fromJson(Map<String, dynamic>.from(decoded)),
      updatedAt: entry.updatedAt,
    );
  }

  Future<void> saveComplaint(String accountKey, Complaint complaint) async {
    await _cache.save(
      key: _detailKey(accountKey, complaint.id),
      accountKey: accountKey,
      payload: complaint.toJson(),
    );
  }

  Future<void> invalidateComplaints(String accountKey) =>
      _cache.invalidate(_listKey(accountKey));

  Future<void> invalidateComplaint(String accountKey, int id) =>
      _cache.invalidate(_detailKey(accountKey, id));

  Object? _decode(String payload) {
    try {
      return jsonDecode(payload);
    } catch (_) {
      return null;
    }
  }
}
