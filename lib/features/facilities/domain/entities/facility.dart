import 'facility_availability.dart';

class Facility {
  const Facility({
    required this.id,
    required this.name,
    required this.imagePath,
    required this.location,
    required this.description,
    required this.rules,
    required this.openingHours,
    required this.capacity,
  });

  final String id;
  final String name;
  final String imagePath;
  final String location;
  final String description;
  final String rules;
  final String openingHours;
  final int capacity;
}

/// Body of `POST /api/v1/facility-reservations`.
///
/// Only the fields documented by the API are sent. Availability, capacity and
/// conflict checks remain the backend's responsibility.
class FacilityReservationRequest {
  const FacilityReservationRequest({
    required this.facilityId,
    required this.date,
    required this.startAt,
    required this.durationMinutes,
    required this.guestCount,
  });

  final String facilityId;
  final String date;
  final String startAt;
  final int durationMinutes;
  final int guestCount;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'facility_id': facilityId,
    'date': date,
    'start_at': startAt,
    'duration_minutes': durationMinutes,
    'guest_count': guestCount,
  };
}

class FacilityReservation {
  const FacilityReservation({
    required this.id,
    required this.facilityId,
    required this.facilityName,
    required this.date,
    required this.startAt,
    required this.endAt,
    required this.durationMinutes,
    required this.guestCount,
    required this.timezone,
    required this.status,
    required this.createdAt,
    this.reference,
    this.rejectionReason,
    this.facilityImagePath,
    this.facilityLocation,
    this.facilityOpeningHours,
    this.facilityMinCapacity,
    this.facilityMaxCapacity,
  });

  final String id;
  final String? reference;
  final String facilityId;
  final String facilityName;
  final String? facilityImagePath;
  final String? facilityLocation;
  final String? facilityOpeningHours;
  final int? facilityMinCapacity;
  final int? facilityMaxCapacity;
  final String date;

  /// Absolute RFC 3339 instants, kept as sent so their original offset is
  /// preserved when displaying or resubmitting.
  final String startAt;
  final String endAt;
  final int durationMinutes;
  final int guestCount;
  final String timezone;
  final String status;
  final String? rejectionReason;
  final String createdAt;

  String get time => FacilityInstantLabel.rangeLabel(startAt, endAt);

  String get durationLabel =>
      FacilityInstantLabel.durationLabel(durationMinutes);

  /// Parses the `data` object from a reservation create/detail response.
  factory FacilityReservation.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid facility reservation response.');
    }
    final map = Map<String, dynamic>.from(json);
    final facility = map['facility'] is Map
        ? Map<String, dynamic>.from(map['facility'] as Map)
        : const <String, dynamic>{};

    final id = _idText(map['id']);
    final facilityId = _idText(facility['id']) ?? _idText(map['facility_id']);
    final date = _text(map['date']);
    final startAt = _text(map['start_at']);
    final endAt = _text(map['end_at']);
    final timezone = _text(map['timezone']);
    final status = _text(map['status']);
    final duration = _int(map['duration_minutes']);
    final guests = _int(map['guest_count']);
    final createdAt = _text(map['created_at']);
    if (id == null ||
        facilityId == null ||
        date == null ||
        startAt == null ||
        endAt == null ||
        timezone == null ||
        status == null ||
        duration == null ||
        guests == null ||
        createdAt == null) {
      throw const FormatException('Incomplete facility reservation response.');
    }

    return FacilityReservation(
      id: id,
      reference: _text(map['reference']),
      facilityId: facilityId,
      facilityName:
          _text(facility['name']) ?? _text(map['facility_name']) ?? '',
      facilityImagePath: _text(facility['image_url']),
      facilityLocation: _text(facility['location']),
      facilityOpeningHours: _text(facility['opening_hours']),
      facilityMinCapacity: _int(facility['min_capacity']),
      facilityMaxCapacity: _int(facility['max_capacity']),
      date: date,
      startAt: startAt,
      endAt: endAt,
      durationMinutes: duration,
      guestCount: guests,
      timezone: timezone,
      status: status,
      rejectionReason: _text(map['rejection_reason']),
      createdAt: createdAt,
    );
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static String? _idText(Object? value) {
    if (value is int) return '$value';
    return _text(value);
  }

  static int? _int(Object? value) {
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
