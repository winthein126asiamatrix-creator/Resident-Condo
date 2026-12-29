import 'package:timezone/timezone.dart' as tz;

import 'app_timezone.dart';

/// The condo's display timezone. API instants are UTC; residents read them in
/// Asia/Yangon (UTC+06:30), converted with the timezone database - never by
/// adding an offset by hand.
const String condoDisplayTimeZone = 'Asia/Yangon';

/// `Sep 26, 2026 · 8:35 PM` in the condo timezone.
String formatCondoTime(DateTime value) =>
    formatTimeInZone(value, condoDisplayTimeZone);

/// `Sep 26, 2026 · 8:35 PM` for [value] read in [timeZone].
///
/// Converts the instant once through the timezone database; never uses the
/// device's local timezone and never adds an offset by hand.
String formatTimeInZone(DateTime value, String timeZone) {
  final local = tz.TZDateTime.from(
    value.toUtc(),
    AppTimezone.locationFor(timeZone),
  );
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${_months[local.month - 1]} ${local.day}, ${local.year} · '
      '$hour:$minute $period';
}

/// Same as [formatCondoTime], with a dash for a missing instant.
String formatCondoTimeOrDash(DateTime? value) =>
    value == null ? '–' : formatCondoTime(value);

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
