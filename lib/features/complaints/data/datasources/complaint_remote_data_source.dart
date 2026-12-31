import 'package:test/core/network/api_end_points.dart';
import 'package:test/core/network/dio_api_service.dart';

import '../../domain/entities/complaint.dart';

class ComplaintRemoteDataSource {
  const ComplaintRemoteDataSource(this._api);

  final DioApiService _api;

  Future<List<ComplaintCategoryOption>> getCategories() async {
    final json = await _api.get<Object?>(
      ApiEndPoints.complaintCategories,
      parse: (data) => data,
    );
    return _parseCategories(json);
  }

  /// `GET /complaints/categories` returns `{"items": [...]}` ordered by the
  /// backend's `sort_order`. Only active, coded options are exposed.
  List<ComplaintCategoryOption> _parseCategories(Object? json) {
    Object? raw = json;
    while (raw is Map) {
      final next = Map<String, dynamic>.from(raw)['items'];
      if (next == null || identical(next, raw)) break;
      raw = next;
    }
    if (raw is! List) {
      return const <ComplaintCategoryOption>[];
    }
    return raw
        .whereType<Map>()
        .map(
          (item) => ComplaintCategoryOption.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .where((option) => option.isActive && option.code.isNotEmpty)
        .toList();
  }
}
