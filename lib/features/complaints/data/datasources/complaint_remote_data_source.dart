import 'package:test/core/network/api_end_points.dart';
import 'package:test/core/network/dio_api_service.dart';

import '../../domain/entities/complaint.dart';

class ComplaintRemoteDataSource {
  const ComplaintRemoteDataSource(this._api);

  final DioApiService _api;

  /// `GET /complaints?page=1&limit=20`.
  Future<ComplaintPageResult> getComplaints({
    int page = 1,
    int limit = 20,
  }) async {
    final json = await _api.get<Object?>(
      ApiEndPoints.complaints,
      query: <String, dynamic>{'page': page, 'limit': limit},
      parse: (data) => data,
    );
    return ComplaintPageResult.fromJson(
      json,
      fallbackPage: page,
      fallbackLimit: limit,
    );
  }

  /// `GET /complaints/{id}`.
  Future<Complaint> getComplaint(int id) async {
    final json = await _api.get<Object?>(
      ApiEndPoints.complaint(id),
      parse: (data) => data,
    );
    return _parseComplaint(json);
  }

  /// `POST /complaints` with the required idempotency key.
  Future<Complaint> createComplaint({
    required String subject,
    required String description,
    required String categoryCode,
    String? location,
    required String idempotencyKey,
  }) async {
    final trimmedLocation = location?.trim() ?? '';
    final body = <String, dynamic>{
      'subject': subject.trim(),
      'description': description.trim(),
      'category_code': categoryCode.trim(),
      if (trimmedLocation.isNotEmpty) 'location': trimmedLocation,
    };
    final json = await _api.post<Object?>(
      ApiEndPoints.complaints,
      data: body,
      options: DioApiService.idempotencyOptions(idempotencyKey),
      parse: (data) => data,
    );
    return _parseComplaint(json);
  }

  /// `POST /complaints/{id}/withdraw` with an empty JSON body.
  Future<Complaint> withdrawComplaint({
    required int id,
    required String idempotencyKey,
  }) async {
    final json = await _api.post<Object?>(
      ApiEndPoints.complaintWithdraw(id),
      data: const <String, dynamic>{},
      options: DioApiService.idempotencyOptions(idempotencyKey),
      parse: (data) => data,
    );
    return _parseComplaint(json);
  }

  /// `POST /complaints/{id}/comments`.
  Future<ComplaintCommentResult> addComment({
    required int id,
    required String message,
    required String idempotencyKey,
  }) async {
    final json = await _api.post<Object?>(
      ApiEndPoints.complaintComments(id),
      data: <String, dynamic>{'message': message.trim()},
      options: DioApiService.idempotencyOptions(idempotencyKey),
      parse: (data) => data,
    );
    return ComplaintCommentResult.fromJson(json);
  }

  /// `GET /complaints/categories`.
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
      final map = Map<String, dynamic>.from(raw);
      final next = map['items'] ?? map['categories'] ?? map['data'];
      if (next == null || identical(next, raw)) break;
      raw = next;
    }
    if (raw is! List) {
      return const <ComplaintCategoryOption>[];
    }
    return raw
        .whereType<Map>()
        .map(
          (item) =>
              ComplaintCategoryOption.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((option) => option.isActive && option.code.isNotEmpty)
        .toList();
  }

  Complaint _parseComplaint(Object? json) {
    if (json is Map) {
      return Complaint.fromJson(Map<String, dynamic>.from(json));
    }
    throw const FormatException('Complaints API response is not an object.');
  }
}
