import 'package:test/features/facilities/domain/entities/facility.dart';
import 'package:test/features/facilities/domain/entities/facility_availability.dart';
import 'package:test/features/facilities/domain/repositories/facility_repository.dart';

/// A facility used by the tests.
Facility sampleFacility() => const Facility(
  id: 'facility-gym',
  name: 'Fitness Centre',
  imagePath: 'assets/images/amenities/gym.jpg',
  location: 'Level 3 · Tower A',
  description: 'A bright, fully equipped fitness centre.',
  rules: 'Please wear indoor shoes.',
  openingHours: '6:00 AM – 10:00 PM',
  capacity: 24,
);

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
  String startAt = '2026-12-24T09:00:00+06:30',
  int durationMinutes = 60,
  int guestCount = 2,
  String status = 'pending',
}) {
  return <String, dynamic>{
    'id': id,
    'facility': <String, dynamic>{'id': facilityId, 'name': facilityName},
    'date': date,
    'start_at': startAt,
    'end_at': '2026-12-24T10:00:00+06:30',
    'timezone': 'Asia/Yangon',
    'status': status,
    'duration_minutes': durationMinutes,
    'guest_count': guestCount,
    'created_at': '2026-12-23T09:00:00+06:30',
  };
}

/// Parses an availability JSON body.
FacilityAvailability parseAvailability(Map<String, dynamic> json) =>
    FacilityAvailability.fromJson(json);

/// One recorded availability request.
class AvailabilityCall {
  AvailabilityCall(this.facilityId, this.date, this.guestCount);

  final String facilityId;
  final String? date;
  final int? guestCount;
}

/// In-memory [FacilityRepository] used to drive the controller tests.
class FakeFacilityRepository implements FacilityRepository {
  FakeFacilityRepository({
    this.facilities = const <Facility>[],
    this.reservations = const <FacilityReservation>[],
    this.availabilityHandler,
    this.createHandler,
  }) : availabilityCalls = <AvailabilityCall>[];

  final List<Facility> facilities;
  final List<FacilityReservation> reservations;
  final List<AvailabilityCall> availabilityCalls;
  final List<FacilityReservationRequest> createCalls =
      <FacilityReservationRequest>[];
  final List<String> idempotencyKeys = <String>[];
  final Future<FacilityAvailability> Function(
    String facilityId, {
    String? date,
    int? guestCount,
  })?
  availabilityHandler;
  final Future<FacilityReservation> Function(
    FacilityReservationRequest request,
  )?
  createHandler;

  @override
  Future<List<Facility>> getFacilities() async => facilities;

  @override
  Future<Facility?> getFacility(String id) async {
    for (final facility in facilities) {
      if (facility.id == id) return facility;
    }
    return null;
  }

  @override
  Future<List<FacilityReservation>> getReservations() async => reservations;

  @override
  Future<FacilityAvailability> getAvailability(
    String facilityId, {
    String? date,
    int? guestCount,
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
}
