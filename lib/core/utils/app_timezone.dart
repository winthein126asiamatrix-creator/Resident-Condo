import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract final class AppTimezone {
  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static tz.Location locationFor(String name) {
    ensureInitialized();
    final normalized = name.trim();
    if (normalized.isEmpty ||
        normalized.toLowerCase() == 'utc' ||
        normalized.toLowerCase() == 'gmt') {
      return tz.UTC;
    }
    try {
      return tz.getLocation(normalized);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// [date] + [time] read as wall-clock time in [timeZone].
  static tz.TZDateTime _dateTimeIn({
    required String date,
    required String time,
    required String timeZone,
  }) {
    final parsedDate = DateTime.tryParse(date) ?? DateTime(1970, 1, 1);
    final parts = time.trim().split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return tz.TZDateTime(
      locationFor(timeZone),
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      hour,
      minute,
    );
  }

  static DateTime toLocalDateTime({
    required String date,
    required String time,
    required String timeZone,
  }) {
    final source = _dateTimeIn(date: date, time: time, timeZone: timeZone);
    return DateTime.fromMillisecondsSinceEpoch(
      source.millisecondsSinceEpoch,
      isUtc: true,
    ).toLocal();
  }

  /// The absolute instant for a service-local [date] + [time].
  static DateTime toUtcDateTime({
    required String date,
    required String time,
    required String timeZone,
  }) {
    return _dateTimeIn(date: date, time: time, timeZone: timeZone).toUtc();
  }

  /// `HH:mm` UTC wall-clock time for a service-local [date] + [time].
  ///
  /// Empty [time] stays empty rather than becoming midnight. Only the time is
  /// returned: callers that must keep the selected local service date (even
  /// when UTC lands on another calendar day) keep their own `date` field.
  static String formatUtcTime({
    required String date,
    required String time,
    required String timeZone,
  }) {
    if (time.trim().isEmpty) return '';
    final utc = toUtcDateTime(date: date, time: time, timeZone: timeZone);
    return '${utc.hour.toString().padLeft(2, '0')}:'
        '${utc.minute.toString().padLeft(2, '0')}';
  }

  static String localDate({
    required String date,
    required String time,
    required String timeZone,
  }) {
    final local = toLocalDateTime(date: date, time: time, timeZone: timeZone);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  static String formatLocalTime({
    required String date,
    required String time,
    required String timeZone,
  }) {
    final local = toLocalDateTime(date: date, time: time, timeZone: timeZone);
    return DateFormat('hh:mm a').format(local);
  }

  /// Today's calendar date (`YYYY-MM-DD`) in [timeZone].
  ///
  /// Resolved from the timezone database rather than the device clock's local
  /// timezone, so a resident travelling abroad still sees the condo's date.
  static String todayDateInZone(String timeZone, {DateTime? now}) {
    final instant = (now ?? DateTime.now()).toUtc();
    final local = tz.TZDateTime.from(instant, locationFor(timeZone));
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
