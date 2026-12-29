import 'package:timezone/timezone.dart' as tz;

import 'package:test/core/utils/app_dates.dart';
import 'package:test/core/utils/app_timezone.dart';
import 'package:test/core/utils/condo_time.dart';

/// Date-only helpers for facility API values.
///
/// Facility `date`, `booking_window.from`, and `booking_window.to` are
/// calendar dates in the facility's timezone. They are never instants, so
/// these helpers keep them as UTC calendar components and never call
/// `toLocal()`.
abstract final class FacilityLocalDate {
  static final RegExp _format = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  static DateTime? tryParse(String? value) {
    final text = value?.trim() ?? '';
    final match = _format.firstMatch(text);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static String format(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Every calendar date in the inclusive booking window, in order.
  ///
  /// The server owns the window; the client only lists those dates for the
  /// date picker. A defensive cap keeps a malformed backend range from
  /// creating an unbounded list.
  static List<String> datesBetween(
    String from,
    String to, {
    int maximumDays = 366,
  }) {
    final start = tryParse(from);
    final end = tryParse(to);
    if (start == null || end == null || end.isBefore(start)) {
      return const <String>[];
    }
    final dates = <String>[];
    for (var offset = 0; offset < maximumDays; offset++) {
      final date = DateTime.utc(start.year, start.month, start.day + offset);
      if (date.isAfter(end)) break;
      dates.add(format(date));
    }
    return dates;
  }
}

/// Formatting helpers for absolute API timestamps.
///
/// API instants are timezone-aware ISO 8601 strings, for example
/// `2026-12-24T18:00:00+06:30` or `2026-12-24T12:00:00Z`. Display converts the
/// instant exactly once through the timezone database into the facility's
/// timezone (never the device timezone, never manual offset arithmetic). The
/// raw timestamp string is kept untouched for API requests.
abstract final class FacilityInstantLabel {
  static final RegExp _clock = RegExp(r'T(\d{2}):(\d{2})');
  static final RegExp _zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  static String _zoneOrDefault(String? timeZone) {
    final zone = timeZone?.trim() ?? '';
    return zone.isEmpty ? condoDisplayTimeZone : zone;
  }

  static String timeLabel(
    String? timestamp, {
    String timeZone = condoDisplayTimeZone,
  }) {
    final text = timestamp?.trim() ?? '';
    if (text.isEmpty) return '';
    final instant = _parseInstant(text);
    if (instant != null) {
      final local = tz.TZDateTime.from(
        instant,
        AppTimezone.locationFor(_zoneOrDefault(timeZone)),
      );
      return AppDates.formatTime(
        DateTime.utc(2000, 1, 1, local.hour, local.minute),
      );
    }
    // A value without a timezone designator is read as its own wall clock
    // rather than being handed to `DateTime.parse`, which would assume the
    // device timezone.
    final match = _clock.firstMatch(text);
    if (match == null) return text;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    return AppDates.formatTime(DateTime.utc(2000, 1, 1, hour, minute));
  }

  static String dateTimeLabel(
    String? timestamp, {
    String timeZone = condoDisplayTimeZone,
  }) {
    final text = timestamp?.trim() ?? '';
    if (text.isEmpty) return '';
    final instant = _parseInstant(text);
    if (instant == null) return text;
    return formatTimeInZone(instant, _zoneOrDefault(timeZone));
  }

  static String rangeLabel(
    String? startAt,
    String? endAt, {
    String timeZone = condoDisplayTimeZone,
  }) {
    final start = timeLabel(startAt, timeZone: timeZone);
    final end = timeLabel(endAt, timeZone: timeZone);
    if (start.isEmpty) return end;
    if (end.isEmpty) return start;
    return '$start – $end';
  }

  static String durationLabel(int? minutes) {
    final value = minutes ?? 0;
    if (value <= 0) return '';
    if (value == 60) return '1 hour';
    if (value % 60 == 0) return '${value ~/ 60} hours';
    if (value < 60) return '$value minutes';
    final hours = value ~/ 60;
    final remainder = value % 60;
    return '$hours ${hours == 1 ? 'hour' : 'hours'} $remainder min';
  }

  static DateTime? _parseInstant(String text) {
    if (!_zoned.hasMatch(text)) return null;
    return DateTime.tryParse(text)?.toUtc();
  }
}

class FacilityBookingWindow {
  const FacilityBookingWindow({required this.from, required this.to});

  final String from;
  final String to;

  factory FacilityBookingWindow.fromJson(Object? json) {
    final map = _mapOf(json);
    final from = _textOf(map['from']);
    final to = _textOf(map['to']);
    if (from == null ||
        to == null ||
        FacilityLocalDate.tryParse(from) == null ||
        FacilityLocalDate.tryParse(to) == null) {
      throw const FormatException('Invalid booking window.');
    }
    return FacilityBookingWindow(from: from, to: to);
  }

  List<String> get dates => FacilityLocalDate.datesBetween(from, to);

  bool contains(String? date) {
    final parsed = FacilityLocalDate.tryParse(date);
    final start = FacilityLocalDate.tryParse(from);
    final end = FacilityLocalDate.tryParse(to);
    if (parsed == null || start == null || end == null) return false;
    return !parsed.isBefore(start) && !parsed.isAfter(end);
  }
}

class FacilityOpeningPeriod {
  const FacilityOpeningPeriod({required this.startAt, required this.endAt});

  final String startAt;
  final String endAt;

  static FacilityOpeningPeriod? tryParse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final startAt = _textOf(map['start_at']);
    final endAt = _textOf(map['end_at']);
    if (startAt == null || endAt == null) return null;
    return FacilityOpeningPeriod(startAt: startAt, endAt: endAt);
  }
}

class FacilityUnavailablePeriod {
  const FacilityUnavailablePeriod({
    required this.startAt,
    required this.endAt,
    this.reason,
  });

  final String startAt;
  final String endAt;
  final String? reason;

  static FacilityUnavailablePeriod? tryParse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final startAt = _textOf(map['start_at']);
    final endAt = _textOf(map['end_at']);
    if (startAt == null || endAt == null) return null;
    return FacilityUnavailablePeriod(
      startAt: startAt,
      endAt: endAt,
      reason: _textOf(map['reason']),
    );
  }
}

class FacilityAvailableStartTime {
  const FacilityAvailableStartTime({
    required this.startAt,
    required this.allowedDurationsMinutes,
    required this.maxAvailableGuests,
  });

  final String startAt;
  final List<int> allowedDurationsMinutes;
  final int maxAvailableGuests;

  /// Parses one server-provided start time.
  ///
  /// Entries without a usable start time or at least one positive allowed
  /// duration are ignored rather than guessed from opening hours.
  static FacilityAvailableStartTime? tryParse(Object? json) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final startAt = _textOf(map['start_at']);
    final maxGuests = _intOf(map['max_available_guests']);
    if (startAt == null || maxGuests == null || maxGuests < 0) return null;

    final rawDurations = map['allowed_durations_minutes'];
    final durations = <int>[];
    if (rawDurations is List) {
      for (final value in rawDurations) {
        final minutes = _intOf(value);
        if (minutes != null && minutes > 0 && !durations.contains(minutes)) {
          durations.add(minutes);
        }
      }
    }
    if (durations.isEmpty) return null;

    return FacilityAvailableStartTime(
      startAt: startAt,
      allowedDurationsMinutes: List<int>.unmodifiable(durations),
      maxAvailableGuests: maxGuests,
    );
  }
}

/// Response of `GET /api/v1/facilities/{facility_id}/availability`.
class FacilityAvailability {
  const FacilityAvailability({
    required this.facilityId,
    required this.date,
    required this.timezone,
    required this.status,
    required this.minCapacity,
    required this.maxCapacity,
    required this.bookingWindow,
    required this.openingPeriods,
    required this.unavailablePeriods,
    required this.availableStartTimes,
    this.generatedAt,
  });

  final String facilityId;
  final String date;
  final String timezone;
  final String status;
  final int minCapacity;
  final int maxCapacity;
  final FacilityBookingWindow bookingWindow;
  final List<FacilityOpeningPeriod> openingPeriods;
  final List<FacilityUnavailablePeriod> unavailablePeriods;
  final List<FacilityAvailableStartTime> availableStartTimes;
  final String? generatedAt;


  /// Only an explicitly active facility may be booked.
  bool get isActive => status.trim().toLowerCase() == 'active';

  bool get hasAvailableStartTimes => availableStartTimes.isNotEmpty;

  /// Validates a resident-entered guest count against facility capacity.
  bool isValidGuestCount(int value) =>
      value >= minCapacity && value <= maxCapacity;

  FacilityAvailableStartTime? startTimeAt(String? startAt) {
    if (startAt == null) return null;
    for (final entry in availableStartTimes) {
      if (entry.startAt == startAt) return entry;
    }
    return null;
  }

  factory FacilityAvailability.fromJson(Object? json) {
    final map = _mapOf(json);
    final facilityId = _textOf(map['facility_id']);
    final date = _textOf(map['date']);
    final timezone = _textOf(map['timezone']);
    final status = _textOf(map['status']);
    final minCapacity = _intOf(map['min_capacity']);
    final maxCapacity = _intOf(map['max_capacity']);
    if (facilityId == null ||
        FacilityLocalDate.tryParse(date) == null ||
        timezone == null ||
        status == null ||
        minCapacity == null ||
        maxCapacity == null ||
        minCapacity < 0 ||
        maxCapacity < minCapacity) {
      throw const FormatException('Invalid facility availability response.');
    }

    final rawOpening = map['opening_periods'];
    final rawUnavailable = map['unavailable_periods'];
    final rawStarts = map['available_start_times'];

    final opening = <FacilityOpeningPeriod>[];
    if (rawOpening is List) {
      for (final value in rawOpening) {
        final period = FacilityOpeningPeriod.tryParse(value);
        if (period != null) opening.add(period);
      }
    }

    final unavailable = <FacilityUnavailablePeriod>[];
    if (rawUnavailable is List) {
      for (final value in rawUnavailable) {
        final period = FacilityUnavailablePeriod.tryParse(value);
        if (period != null) unavailable.add(period);
      }
    }

    final starts = <FacilityAvailableStartTime>[];
    if (rawStarts is List) {
      for (final value in rawStarts) {
        final entry = FacilityAvailableStartTime.tryParse(value);
        if (entry != null) starts.add(entry);
      }
    }

    return FacilityAvailability(
      facilityId: facilityId,
      date: date!,
      timezone: timezone,
      status: status,
      minCapacity: minCapacity,
      maxCapacity: maxCapacity,
      bookingWindow: FacilityBookingWindow.fromJson(map['booking_window']),
      openingPeriods: List<FacilityOpeningPeriod>.unmodifiable(opening),
      unavailablePeriods: List<FacilityUnavailablePeriod>.unmodifiable(
        unavailable,
      ),
      availableStartTimes: List<FacilityAvailableStartTime>.unmodifiable(
        starts,
      ),
      generatedAt: _textOf(map['generated_at']),
    );
  }
}

Map<String, dynamic> _mapOf(Object? value) {
  if (value is! Map) {
    throw const FormatException('Expected a JSON object.');
  }
  return Map<String, dynamic>.from(value);
}

String? _textOf(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}
