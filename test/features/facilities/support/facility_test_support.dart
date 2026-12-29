import 'package:dio/dio.dart';
import 'package:test/core/network/api_exception.dart';
import 'package:test/core/network/dio_api_service.dart';
import 'package:test/core/network/token_storage.dart';
import 'package:test/core/utils/app_timezone.dart';
import 'package:test/features/facilities/domain/entities/facility.dart';
import 'package:test/features/facilities/domain/entities/facility_availability.dart';
import 'package:test/features/facilities/domain/repositories/facility_repository.dart';

/// A facility used by the tests, shaped like an API response.
Facility sampleFacility({
  String id = 'facility-gym',
  String name = 'Fitness Centre',
  String status = 'active',
  int minCapacity = 1,
  int maxCapacity = 6,
  int? reservationCount = 2,
  String? imageUrl = 'https://example.test/facilities/gym.jpg',
  String? timeZone = 'Asia/Yangon',
}) => Facility(
  id: id,
  name: name,
  imageUrl: imageUrl,
  location: 'Level 3 · Tower A',
  description: 'A bright, fully equipped fitness centre.',
  rules: 'Please wear indoor shoes.',
  openingHoursDisplay: '6:00 AM – 10:00 PM',
  openingHoursTimezone: timeZone,
  minCapacity: minCapacity,
  maxCapacity: maxCapacity,
  status: status,
  reservationCount: reservationCount,
);

/// Builds the JSON body of a facility resource.
Map<String, dynamic> facilityJson({
  String id = 'facility-gym',
  String name = 'Fitness Centre',
  String? imageUrl = 'https://example.test/facilities/gym.jpg',
  String location = 'Level 3 · Tower A',
  String description = 'A bright, fully equipped fitness centre.',
  String rules = 'Please wear indoor shoes.',
  String openingHoursDisplay = '6:00 AM – 10:00 PM',
  String? openingHoursTimezone = 'Asia/Yangon',
  int minCapacity = 1,
  int maxCapacity = 6,
  String status = 'active',
  int? reservationCount = 2,
}) => <String, dynamic>{
  'id': id,
  'name': name,
  'image_url': imageUrl,
  'location': location,
  'description': description,
  'rules': rules,
  'opening_hours': <String, dynamic>{
    'timezone': openingHoursTimezone,
    'display': openingHoursDisplay,
  },
  'min_capacity': minCapacity,
  'max_capacity': maxCapacity,
  'status': status,
  'reservation_count': reservationCount,
};

/// Today's calendar date in the facility's display timezone.
String facilityToday() => AppTimezone.todayDateInZone('Asia/Yangon');

/// [date] shifted by [days], still formatted as `YYYY-MM-DD`.
String dateOffset(String date, int days) {
  final parsed = FacilityLocalDate.tryParse(date)!;
  final shifted = DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day + days,
  );
  return FacilityLocalDate.format(shifted);
}

/// Builds the JSON body of a facility availability response.
Map<String, dynamic> availabilityJson({
  String facilityId = 'facility-gym',
  String date = '2026-12-24',
  String status = 'active',
  int minCapacity = 1,
  int maxCapacity = 6,
  String? generatedAt,
  String? windowFrom,
  String? windowTo,
  List<Object?>? openingPeriods,
  List<Object?>? unavailablePeriods,
  List<Object?>? startTimes,
}) {
  final from = windowFrom ?? date;
  final to = windowTo ?? date;
  return <String, dynamic>{
    'facility_id': facilityId,
    'date': date,
    'timezone': 'Asia/Yangon',
    'status': status,
    'min_capacity': minCapacity,
    'max_capacity': maxCapacity,
    'booking_window': <String, dynamic>{'from': from, 'to': to},
    'opening_periods':
        openingPeriods ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'start_at': instantAt(date, 6, 0),
            'end_at': instantAt(date, 22, 0),
          },
        ],
    'unavailable_periods':
        unavailablePeriods ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'start_at': instantAt(date, 12, 0),
            'end_at': instantAt(date, 13, 0),
            'reason': 'Maintenance',
          },
        ],
    'available_start_times':
        startTimes ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'start_at': instantAt(date, 9, 0),
            'allowed_durations_minutes': <int>[60, 120],
            'max_available_guests': 4,
          },
          <String, dynamic>{
            'start_at': instantAt(date, 14, 0),
            'allowed_durations_minutes': <int>[45],
            'max_available_guests': 2,
          },
        ],
    'generated_at': generatedAt,
  };
}

/// An RFC 3339 timestamp on [date] at the given wall clock hour and minute,
/// with the +06:30 offset the sample facility uses.
String instantAt(String date, int hour, int minute) =>
    '${date}T'
    '${hour.toString().padLeft(2, '0')}:'
    '${minute.toString().padLeft(2, '0')}:00+06:30';

/// Builds the JSON body of a facility reservation response.
Map<String, dynamic> reservationJson({
  String id = 'RES-100',
  String facilityId = 'facility-gym',
  String facilityName = 'Fitness Centre',
  String date = '2026-12-24',
  String? startAt,
  int durationMinutes = 60,
  int guestCount = 2,
  String status = 'pending',
  String? createdAt,
  bool canCancel = false,
  String? rejectionReason,
  String? cancelledAt,
  String? reference = 'FAC-100',
  String? facilityImageUrl = 'https://example.test/facilities/gym.jpg',
}) {
  final start = startAt ?? instantAt(date, 9, 0);
  return <String, dynamic>{
    'id': id,
    'reference': reference,
    'facility': <String, dynamic>{
      'id': facilityId,
      'name': facilityName,
      'image_url': facilityImageUrl,
      'location': 'Level 3 · Tower A',
      'opening_hours': <String, dynamic>{
        'timezone': 'Asia/Yangon',
        'display': '6:00 AM – 10:00 PM',
      },
      'min_capacity': 1,
      'max_capacity': 6,
    },
    'date': date,
    'start_at': start,
    'end_at': _endAtFor(start, durationMinutes),
    'timezone': 'Asia/Yangon',
    'status': status,
    'duration_minutes': durationMinutes,
    'guest_count': guestCount,
    'created_at': createdAt ?? '2026-12-23T09:00:00+06:30',
    'can_cancel': canCancel,
    'rejection_reason': rejectionReason,
    'cancelled_at': cancelledAt,
  };
}

String _endAtFor(String startAt, int durationMinutes) {
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(Z|[+-]\d{2}:?\d{2})$',
  ).firstMatch(startAt);
  if (match == null) return startAt;
  final start = DateTime.utc(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  ).add(Duration(minutes: durationMinutes));
  final zone = match.group(7)!;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${start.year.toString().padLeft(4, '0')}-${two(start.month)}-'
      '${two(start.day)}T${two(start.hour)}:${two(start.minute)}:'
      '${two(start.second)}$zone';
}

/// Parses an availability JSON body.
FacilityAvailability parseAvailability(Map<String, dynamic> json) =>
    FacilityAvailability.fromJson(json);

/// One recorded availability request.
class AvailabilityCall {
  AvailabilityCall(this.facilityId, this.date, this.guestCount);

  final String facilityId;
  final String date;
  final int guestCount;
}

/// In-memory [FacilityRepository] used to drive the controller tests.
class FakeFacilityRepository implements FacilityRepository {
  FakeFacilityRepository({
    this.facilities = const <Facility>[],
    this.cachedFacilities,
    this.reservations = const <FacilityReservation>[],
    this.cachedReservations,
    this.availabilityHandler,
    this.createHandler,
    this.getFacilityHandler,
    this.getReservationHandler,
    this.cancelHandler,
    this.refreshHandler,
    this.facilitiesError,
    this.refreshError,
  });

  final List<Facility> facilities;
  final List<Facility>? cachedFacilities;
  final List<FacilityReservation> reservations;
  final List<FacilityReservation>? cachedReservations;
  final List<AvailabilityCall> availabilityCalls = <AvailabilityCall>[];
  final List<FacilityReservationRequest> createCalls =
      <FacilityReservationRequest>[];
  final List<String> idempotencyKeys = <String>[];
  final List<FacilityReservation> cancelCalls = <FacilityReservation>[];
  final Future<FacilityAvailability> Function(
    String facilityId, {
    required String date,
    required int guestCount,
  })?
  availabilityHandler;
  final Future<FacilityReservation> Function(
    FacilityReservationRequest request,
  )?
  createHandler;
  final Future<Facility> Function(String id)? getFacilityHandler;
  final Future<FacilityReservation> Function(String id)? getReservationHandler;
  final Future<FacilityReservation> Function(FacilityReservation reservation)?
  cancelHandler;
  final Future<FacilityReservationRefreshResult> Function()? refreshHandler;
  Object? facilitiesError;
  Object? refreshError;

  @override
  Future<List<Facility>> getFacilities() async {
    final error = facilitiesError;
    if (error != null) throw error;
    return facilities;
  }

  @override
  Future<List<Facility>?> getCachedFacilities() async => cachedFacilities;

  @override
  Future<Facility> getFacility(String id) async {
    final handler = getFacilityHandler;
    if (handler != null) return handler(id);
    for (final facility in facilities) {
      if (facility.id == id) return facility;
    }
    throw const ApiException(
      'Facility not found.',
      kind: ApiFailureKind.notFound,
      statusCode: 404,
    );
  }

  @override
  Future<List<FacilityReservation>> getReservations() async => reservations;

  @override
  Future<List<FacilityReservation>?> getCachedReservations() async =>
      cachedReservations;

  @override
  Future<FacilityReservationRefreshResult> refreshReservations() async {
    final handler = refreshHandler;
    if (handler != null) return handler();
    final error = refreshError;
    if (error != null) throw error;
    return FacilityReservationRefreshResult(
      reservations: reservations.isNotEmpty
          ? reservations
          : (cachedReservations ?? const <FacilityReservation>[]),
    );
  }

  @override
  Future<FacilityReservation> getReservation(String id) async {
    final handler = getReservationHandler;
    if (handler != null) return handler(id);
    for (final reservation in reservations) {
      if (reservation.id == id) return reservation;
    }
    for (final reservation in cachedReservations ?? const <FacilityReservation>[]) {
      if (reservation.id == id) return reservation;
    }
    throw const ApiException(
      'Reservation not found.',
      kind: ApiFailureKind.notFound,
      statusCode: 404,
    );
  }

  @override
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    required String date,
    required int guestCount,
  }) {
    availabilityCalls.add(AvailabilityCall(facilityId, date, guestCount));
    final handler = availabilityHandler;
    if (handler == null) {
      throw UnimplementedError();
    }
    return handler(facilityId, date: date, guestCount: guestCount);
  }

  @override
  Future<FacilityReservation> createReservation(
    FacilityReservationRequest request, {
    required String idempotencyKey,
  }) {
    createCalls.add(request);
    idempotencyKeys.add(idempotencyKey);
    final handler = createHandler;
    if (handler == null) {
      throw UnimplementedError();
    }
    return handler(request);
  }

  @override
  Future<FacilityReservation> cancelReservation(
    FacilityReservation reservation,
  ) {
    cancelCalls.add(reservation);
    final handler = cancelHandler;
    if (handler == null) {
      throw UnimplementedError();
    }
    return handler(reservation);
  }
}

class MemoryTokenStorage implements TokenStorage {
  @override
  Future<AuthTokens?> readTokens() async => null;

  @override
  Future<bool> writeTokens(AuthTokens tokens) async => true;

  @override
  Future<void> clearTokens() async {}
}

/// A [DioApiService] stand-in that records requests and returns queued payloads
/// or errors per path, without touching the network.
class FakeDioApiService extends DioApiService {
  FakeDioApiService()
    : super(
        tokenStorage: MemoryTokenStorage(),
        baseUrl: 'https://example.test/api/v1',
      );

  final List<String> requestedPaths = <String>[];
  final List<Object?> postedBodies = <Object?>[];
  final List<Options?> capturedOptions = <Options?>[];
  final List<Map<String, dynamic>?> queries = <Map<String, dynamic>?>[];
  final Map<String, Object?> payloadsByPath = <String, Object?>{};
  final Map<String, Object?> errorsByPath = <String, Object?>{};
  Map<String, dynamic>? lastQuery;
  Object? payload;
  Object? error;

  @override
  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    requestedPaths.add(path);
    queries.add(query);
    lastQuery = query;
    final failure = errorsByPath[path] ?? error;
    if (failure != null) throw failure;
    final value = payloadsByPath.containsKey(path)
        ? payloadsByPath[path]
        : payload;
    if (parse == null) return value as T;
    return parse(value);
  }

  @override
  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
    JsonParser<T>? parse,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    requestedPaths.add(path);
    queries.add(query);
    postedBodies.add(data);
    capturedOptions.add(options);
    final failure = errorsByPath[path] ?? error;
    if (failure != null) throw failure;
    final value = payloadsByPath.containsKey(path)
        ? payloadsByPath[path]
        : payload;
    if (parse == null) return value as T;
    return parse(value);
  }
}
