import '../../../../core/network/api_end_points.dart';
import '../../../../core/network/dio_api_service.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';

/// Facilities API endpoints used by the resident booking flow.
///
/// Every request goes through the shared [DioApiService], so bearer auth,
/// token refresh, timeouts, logging and API error translation match the rest
/// of the app. This data source only parses responses; it never generates
/// availability, durations, capacity or booking rules.
class FacilityRemoteDataSource {
  const FacilityRemoteDataSource(this._service);

  final DioApiService _service;

  /// `GET /api/v1/facilities/{facility_id}/availability`.
  ///
  /// [date] is omitted on the first request and [guestCount] is only sent once
  /// the resident has a valid guest count.
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    String? date,
    int? guestCount,
  }) async {
    final query = <String, dynamic>{};
    final trimmedDate = date?.trim() ?? '';
    if (trimmedDate.isNotEmpty) {
      query['date'] = trimmedDate;
    }
    if (guestCount != null) {
      query['guest_count'] = guestCount;
    }

    final response = await _service.get<Object?>(
      ApiEndPoints.facilityAvailability(facilityId),
      query: query.isEmpty ? null : query,
      parse: (json) => json,
    );
    return FacilityAvailability.fromJson(_unwrapData(response));
  }

  /// `POST /api/v1/facility-reservations`.
  ///
  /// The backend remains the authority for final availability, capacity and
  /// conflict validation. A fresh idempotency key protects the mutation.
  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  }) async {
    final response = await _service.post<Object?>(
      ApiEndPoints.facilityReservations,
      data: request.toJson(),
      options: DioApiService.idempotencyOptions(idempotencyKey),
      parse: (json) => json,
    );
    final payload = _unwrapData(response);
    return FacilityReservation.fromJson(payload);
  }

  static Object? _unwrapData(Object? json) {
    if (json is! Map) {
      throw const FormatException('Unexpected facilities API response.');
    }
    final map = Map<String, dynamic>.from(json);
    if (map['success'] == false) {
      throw const FormatException('Facilities API request was not successful.');
    }
    final data = map['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    // Tolerate a direct resource payload for compatibility with endpoints
    // that do not add the standard envelope, but never treat null as success.
    if (map.containsKey('facility_id') ||
        map.containsKey('id') ||
        map.containsKey('date')) {
      return map;
    }
    throw const FormatException('Facilities API response has no data object.');
  }
}
