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

  /// `GET /api/v1/facilities`.
  Future<List<Facility>> getFacilities() async {
    final response = await _service.get<Object?>(
      ApiEndPoints.facilities,
      parse: (json) => json,
    );
    final map = _unwrapData(response);
    final items = map['items'];
    if (items is! List) {
      throw const FormatException('Facilities API response has no items list.');
    }
    return items.map((item) => Facility.fromJson(item)).toList(growable: false);
  }

  /// `GET /api/v1/facilities/{facility_id}`.
  Future<Facility> getFacility(String facilityId) async {
    final response = await _service.get<Object?>(
      ApiEndPoints.facility(facilityId),
      parse: (json) => json,
    );
    return Facility.fromJson(_unwrapData(response));
  }

  /// `GET /api/v1/facilities/{facility_id}/availability`.
  ///
  /// Both [date] (`YYYY-MM-DD`, in the facility timezone) and [guestCount]
  /// (at least 1) are required by the API and are always sent.
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    required String date,
    required int guestCount,
  }) async {
    final trimmedDate = date.trim();
    if (trimmedDate.isEmpty || guestCount < 1) {
      throw ArgumentError(
        'Availability requires a date and a guest count of at least 1.',
      );
    }
    final response = await _service.get<Object?>(
      ApiEndPoints.facilityAvailability(facilityId),
      query: <String, dynamic>{
        'date': trimmedDate,
        'guest_count': guestCount,
      },
      parse: (json) => json,
    );
    return FacilityAvailability.fromJson(_unwrapData(response));
  }

  /// `POST /api/v1/facility-reservations`.
  ///
  /// The backend remains the authority for final availability, capacity and
  /// conflict validation. [idempotencyKey] protects the mutation.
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
    return FacilityReservation.fromJson(_unwrapData(response));
  }

  /// `GET /api/v1/facility-reservations/{reservation_id}`.
  Future<FacilityReservation> getReservation(String reservationId) async {
    final response = await _service.get<Object?>(
      ApiEndPoints.facilityReservation(reservationId),
      parse: (json) => json,
    );
    return FacilityReservation.fromJson(_unwrapData(response));
  }

  /// `POST /api/v1/facility-reservations/{reservation_id}/cancel`.
  ///
  /// The backend answers with only `id`, `status` and `cancelled_at`; the full
  /// record is fetched separately through [getReservation].
  Future<FacilityReservationCancellation> cancelReservation(
    String reservationId,
  ) async {
    final response = await _service.post<Object?>(
      ApiEndPoints.facilityReservationCancel(reservationId),
      parse: (json) => json,
    );
    return FacilityReservationCancellation.fromJson(_unwrapData(response));
  }

  static Map<String, dynamic> _unwrapData(Object? json) {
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
    if (map.containsKey('items') ||
        map.containsKey('facility_id') ||
        map.containsKey('id') ||
        map.containsKey('date')) {
      return map;
    }
    throw const FormatException('Facilities API response has no data object.');
  }
}
