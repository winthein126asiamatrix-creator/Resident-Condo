import 'package:test/core/utils/condo_time.dart';

import 'facility_availability.dart';

/// A facility returned by `GET /api/v1/facilities` and
/// `GET /api/v1/facilities/{facility_id}`.
class Facility {
  const Facility({
    required this.id,
    required this.name,
    this.imageUrl,
    required this.location,
    required this.description,
    required this.rules,
    required this.openingHoursDisplay,
    this.openingHoursTimezone,
    required this.minCapacity,
    required this.maxCapacity,
    required this.status,
    this.reservationCount,
  });

  final String id;
  final String name;
  final String? imageUrl;
  final String location;
  final String description;
  final String rules;

  /// Human readable opening hours, as provided by the API.
  final String openingHoursDisplay;

  /// IANA timezone the facility's opening hours and booking dates use.
  final String? openingHoursTimezone;
  final int minCapacity;
  final int maxCapacity;

  /// Server owned status; only `active` facilities may be booked.
  final String status;

  /// Number of reservations reported by the API for this facility.
  final int? reservationCount;

  bool get isActive => status.trim().toLowerCase() == 'active';

  /// The timezone used for calendar dates and displayed instants.
  String get timeZone {
    final zone = openingHoursTimezone?.trim() ?? '';
    return zone.isEmpty ? condoDisplayTimeZone : zone;
  }

  String get capacityLabel => minCapacity == maxCapacity
      ? '$maxCapacity guests'
      : '$minCapacity–$maxCapacity guests';

  factory Facility.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid facility response.');
    }
    final map = Map<String, dynamic>.from(json);
    final id = _idText(map['id']);
    final name = _text(map['name']);
    final minCapacity = _int(map['min_capacity']);
    final maxCapacity = _int(map['max_capacity']);
    if (id == null ||
        name == null ||
        minCapacity == null ||
        maxCapacity == null ||
        minCapacity < 0 ||
        maxCapacity < minCapacity) {
      throw const FormatException('Incomplete facility response.');
    }

    final opening = map['opening_hours'];
    String? display;
    String? zone;
    if (opening is Map) {
      final openingMap = Map<String, dynamic>.from(opening);
      display = _text(openingMap['display']);
      zone = _text(openingMap['timezone']);
    } else if (opening is String) {
      display = _text(opening);
    }

    return Facility(
      id: id,
      name: name,
      imageUrl: _text(map['image_url']) ?? _text(map['imageUrl']),
      location: _text(map['location']) ?? '',
      description: _text(map['description']) ?? '',
      rules: _text(map['rules']) ?? '',
      openingHoursDisplay: display ?? '',
      openingHoursTimezone: zone,
      minCapacity: minCapacity,
      maxCapacity: maxCapacity,
      status: _text(map['status']) ?? '',
      reservationCount: _int(map['reservation_count']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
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

/// A reservation returned by the reservation create/detail endpoints.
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
    this.facilityImageUrl,
    this.facilityLocation,
    this.facilityOpeningHours,
    this.facilityMinCapacity,
    this.facilityMaxCapacity,
    this.canCancel = false,
    this.cancelledAt,
  });

  final String id;
  final String? reference;
  final String facilityId;
  final String facilityName;
  final String? facilityImageUrl;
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

  /// Server authority on whether this reservation may still be cancelled.
  final bool canCancel;

  /// When the cancellation was recorded, in the API's timezone-aware format.
  final String? cancelledAt;

  String get time => FacilityInstantLabel.rangeLabel(
    startAt,
    endAt,
    timeZone: timezone,
  );

  String get durationLabel =>
      FacilityInstantLabel.durationLabel(durationMinutes);

  FacilityReservation copyWith({
    String? status,
    String? cancelledAt,
    bool? canCancel,
    String? rejectionReason,
  }) => FacilityReservation(
    id: id,
    reference: reference,
    facilityId: facilityId,
    facilityName: facilityName,
    facilityImageUrl: facilityImageUrl,
    facilityLocation: facilityLocation,
    facilityOpeningHours: facilityOpeningHours,
    facilityMinCapacity: facilityMinCapacity,
    facilityMaxCapacity: facilityMaxCapacity,
    date: date,
    startAt: startAt,
    endAt: endAt,
    durationMinutes: durationMinutes,
    guestCount: guestCount,
    timezone: timezone,
    status: status ?? this.status,
    rejectionReason: rejectionReason ?? this.rejectionReason,
    createdAt: createdAt,
    canCancel: canCancel ?? this.canCancel,
    cancelledAt: cancelledAt ?? this.cancelledAt,
  );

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
      facilityImageUrl: _text(facility['image_url']),
      facilityLocation: _text(facility['location']),
      facilityOpeningHours: _openingHoursText(facility['opening_hours']),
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
      canCancel: _bool(map['can_cancel']) ?? false,
      cancelledAt: _text(map['cancelled_at']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'reference': reference,
    'facility': <String, dynamic>{
      'id': facilityId,
      'name': facilityName,
      'image_url': facilityImageUrl,
      'location': facilityLocation,
      'opening_hours': facilityOpeningHours == null
          ? null
          : <String, dynamic>{'display': facilityOpeningHours},
      'min_capacity': facilityMinCapacity,
      'max_capacity': facilityMaxCapacity,
    },
    'date': date,
    'start_at': startAt,
    'end_at': endAt,
    'duration_minutes': durationMinutes,
    'guest_count': guestCount,
    'timezone': timezone,
    'status': status,
    'rejection_reason': rejectionReason,
    'created_at': createdAt,
    'can_cancel': canCancel,
    'cancelled_at': cancelledAt,
  };
}

/// Partial response of `POST /api/v1/facility-reservations/{id}/cancel`.
///
/// The backend only confirms the identity, new status and cancellation time;
/// the full reservation is re-fetched separately.
class FacilityReservationCancellation {
  const FacilityReservationCancellation({
    required this.id,
    required this.status,
    this.cancelledAt,
  });

  final String id;
  final String status;
  final String? cancelledAt;

  factory FacilityReservationCancellation.fromJson(Object? json) {
    if (json is! Map) {
      throw const FormatException('Invalid cancellation response.');
    }
    final map = Map<String, dynamic>.from(json);
    final id = _idText(map['id']);
    final status = _text(map['status']);
    if (id == null || status == null) {
      throw const FormatException('Incomplete cancellation response.');
    }
    return FacilityReservationCancellation(
      id: id,
      status: status,
      cancelledAt: _text(map['cancelled_at']),
    );
  }
}

String? _openingHoursText(Object? value) {
  if (value is Map) {
    return _text(Map<String, dynamic>.from(value)['display']);
  }
  return _text(value);
}

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

String? _idText(Object? value) {
  if (value is int) return '$value';
  return _text(value);
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool? _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  return null;
}
