import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/app_timezone.dart';
import '../entities/condo_service.dart';

/// The booking periods a time slot can fall into, derived from the slot's
/// actual start time (never from its position in a list).
enum ServiceTimePeriod {
  morning,
  afternoon;

  /// Ordered as shown in the UI: Morning, Afternoon.
  static const List<ServiceTimePeriod> ordered = ServiceTimePeriod.values;

  String get label => switch (this) {
    ServiceTimePeriod.morning => 'Morning',
    ServiceTimePeriod.afternoon => 'Afternoon',
  };

  /// Icon tint in the selected state stays with the caller; this is the glyph.
  static ServiceTimePeriod fromMinutes(int minutesOfDay) {
    if (minutesOfDay < _noonMinutes) return ServiceTimePeriod.morning;
    return ServiceTimePeriod.afternoon;
  }
}

/// Morning ends at 12:00 (noon); all generated afternoon slots are 12:00-16:59.
const int _noonMinutes = 12 * 60;

/// One cell in a month grid. Pure data; rendering lives in the widget layer.
@immutable
class ServiceCalendarDay {
  const ServiceCalendarDay({
    required this.date,
    required this.inCurrentMonth,
    required this.isPast,
    required this.hasAvailableSlots,
    required this.isSelectable,
    required this.isSelected,
    required this.isToday,
  });

  /// Date-only (local) calendar day this cell represents.
  final DateTime date;

  /// False for the leading/trailing days that pad the month grid.
  final bool inCurrentMonth;

  /// Strictly before today (date-only, local). Past dates can't be selected.
  final bool isPast;

  /// At least one available booking slot exists for this date.
  final bool hasAvailableSlots;

  /// The user may select this day.
  final bool isSelectable;

  /// This day is the currently selected booking date.
  final bool isSelected;

  /// This day is today.
  final bool isToday;

  /// `yyyy-MM-dd` key matching [ServiceAvailableDate.date].
  String get key => ServiceScheduling.dateKey(date);
}

/// Pure date/slot logic shared by the scheduling UI and its tests.
///
/// No network, no GetX, no Flutter rendering. Calendar dates and slot labels
/// use the service timezone; absolute instants are compared as UTC.
abstract final class ServiceScheduling {
  static const List<String> weekdayLabels = <String>[
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
    'Su',
  ];

  // --- Dates ---------------------------------------------------------------

  /// Local date-only value (midnight), dropping any time component.
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Local date-only "today". Injectable for tests via [now].
  static DateTime today([DateTime? now]) => dateOnly(now ?? DateTime.now());

  /// Calendar today in [timezone], never inferred from the device timezone.
  ///
  /// A supplied [now] is an absolute instant and is converted to UTC before it
  /// is rendered in the service location. The returned value is a date-only,
  /// naive `DateTime` suitable for `yyyy-MM-dd` keys and calendar arithmetic.
  static DateTime todayInTimezone(String timezone, [DateTime? now]) {
    final instant = (now ?? DateTime.now()).toUtc();
    final local = tz.TZDateTime.from(instant, _serviceLocation(timezone));
    return DateTime(local.year, local.month, local.day);
  }

  /// First day of the month containing [value], at midnight.
  static DateTime firstOfMonth(DateTime value) =>
      DateTime(value.year, value.month, 1);

  /// Adds whole months, keeping the day where it exists, clamping to the last
  /// day of shorter months. Correctly handles negative [months].
  ///
  /// (`AppDates.addMonths` truncates toward zero and breaks across year
  /// boundaries for negative deltas, so month navigation uses this instead.)
  static DateTime addMonths(DateTime value, int months) {
    final total = value.year * 12 + (value.month - 1) + months;
    final year = total ~/ 12; // total is non-negative for real calendar years
    final month = total % 12 + 1;
    final lastDay = daysInMonth(year, month);
    final day = value.day > lastDay ? lastDay : value.day;
    return DateTime(year, month, day);
  }

  /// Number of days in [month] of [year]. Correctly handles leap years.
  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  /// Number of leading blank cells before day 1, Monday-first.
  ///
  /// Dart `weekday` is Mon=1..Sun=7, so a month starting on Monday needs 0
  /// leading cells and one starting on Sunday needs 6.
  static int leadingBlanks(DateTime firstOfMonth) =>
      (firstOfMonth.weekday - DateTime.monday).clamp(0, 6);

  /// `yyyy-MM-dd` key, matching [ServiceAvailableDate.date].
  static String dateKey(DateTime value) {
    final d = dateOnly(value);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  /// Parses a `yyyy-MM-dd` key back to a local date-only value, or null.
  static DateTime? parseDateKey(String key) {
    final parsed = DateTime.tryParse(key.trim());
    if (parsed == null) return null;
    return dateOnly(parsed);
  }

  /// Reuses [AppDates.formatMonthYear] for the header ("December 2026").
  static String formatMonthYear(DateTime value) =>
      AppDates.formatMonthYear(value);

  /// Reuses [AppDates.formatShort] ("Dec 1").
  static String formatDateShort(DateTime value) => AppDates.formatShort(value);

  /// Reuses [AppDates.format] ("Dec 1, 2026").
  static String formatDate(DateTime value) => AppDates.format(value);

  /// Strictly before today (date-only comparison).
  static bool isPast(DateTime value, [DateTime? now]) =>
      dateOnly(value).isBefore(today(now));

  /// Service-timezone-aware variant of [isPast].
  static bool isPastInTimezone(
    DateTime value,
    String timezone, [
    DateTime? now,
  ]) => dateOnly(value).isBefore(todayInTimezone(timezone, now));

  // --- Unavailable-period driven booking slots ------------------------------

  /// Strict `HH:mm` (or `H:mm`) minutes-of-day, or null when invalid.
  static int? _minutesOfHhmm(String? raw) {
    if (raw == null) return null;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// Validated working window + slot duration for one service, or null.
  ///
  /// Null means "generate no slots": missing/invalid settings never fall back
  /// to a hardcoded schedule.
  static _BookingWindow? _resolveBookingWindow(
    ServiceBookingTimeSettings? settings,
  ) {
    if (settings == null) return null;
    final duration = settings.durationMinutes;
    final open = _minutesOfHhmm(settings.availabilityStartTime);
    final close = _minutesOfHhmm(settings.availabilityEndTime);
    if (duration == null || duration <= 0 || open == null || close == null) {
      return null;
    }
    if (close <= open || duration > close - open) return null;
    return _BookingWindow(
      openMinutes: open,
      closeMinutes: close,
      durationMinutes: duration,
    );
  }

  /// Generates booking slots for [date] in [timezone], disabling slots that
  /// overlap any [unavailablePeriods] or whose start is reached/past.
  ///
  /// Slots start at [openMinutes] and advance by [durationMinutes] while the
  /// whole slot fits before [closeMinutes] (end exclusive). Pure; uses
  /// half-open overlap.
  static List<ServiceTimeSlot> generatedDailySlots(
    DateTime date,
    String timezone,
    List<UnavailablePeriod> unavailablePeriods, {
    required int openMinutes,
    required int closeMinutes,
    required int durationMinutes,
    DateTime? now,
  }) {
    final location = _serviceLocation(timezone);
    final day = dateOnly(date);
    final key = dateKey(day);
    final nowAbs = (now ?? DateTime.now()).toUtc();
    final result = <ServiceTimeSlot>[];
    var id = 0;
    for (
      var startMinutes = openMinutes;
      startMinutes + durationMinutes <= closeMinutes;
      startMinutes += durationMinutes
    ) {
      final endMinutes = startMinutes + durationMinutes;
      final startLocal = tz.TZDateTime(
        location,
        day.year,
        day.month,
        day.day,
        startMinutes ~/ 60,
        startMinutes % 60,
      );
      final endLocal = tz.TZDateTime(
        location,
        day.year,
        day.month,
        day.day,
        endMinutes ~/ 60,
        endMinutes % 60,
      );
      final startAbs = DateTime.fromMillisecondsSinceEpoch(
        startLocal.millisecondsSinceEpoch,
        isUtc: true,
      );
      final endAbs = DateTime.fromMillisecondsSinceEpoch(
        endLocal.millisecondsSinceEpoch,
        isUtc: true,
      );
      final past = !startAbs.isAfter(nowAbs); // slot already started/past
      final unavailable = slotOverlapsUnavailable(
        startAbs,
        endAbs,
        unavailablePeriods,
      );
      final startLabel = _hhmm(startMinutes);
      final endLabel = _hhmm(endMinutes);
      result.add(
        ServiceTimeSlot(
          id: id,
          startTime: startLabel,
          endTime: endLabel,
          status: (past || unavailable) ? 'unavailable' : 'available',
          sourceDate: key,
          sourceStartTime: startLabel,
          sourceEndTime: endLabel,
          displayStartTime: startLabel,
          displayEndTime: endLabel,
          timezone: timezone,
        ),
      );
      id++;
    }
    return result;
  }

  /// Half-open `[start, end)` overlap: `slotStart < unavailableEnd && slotEnd > unavailableStart`.
  static bool slotOverlapsUnavailable(
    DateTime slotStart,
    DateTime slotEnd,
    List<UnavailablePeriod> unavailablePeriods,
  ) {
    for (final period in unavailablePeriods) {
      if (slotStart.isBefore(period.end) && slotEnd.isAfter(period.start)) {
        return true;
      }
    }
    return false;
  }

  /// Whether [timezone] is a known IANA location (or `UTC`/`GMT`).
  ///
  /// Trims input; `UTC`/`GMT` are accepted case-insensitively. Returns false
  /// for empty/unknown names. Never consults the device timezone. Shares the
  /// same `tz` database as [_serviceLocation]; does not silently substitute.
  static bool isSupportedTimezone(String timezone) {
    AppTimezone.ensureInitialized();
    final normalized = timezone.trim();
    if (normalized.isEmpty) return false;
    if (normalized.toLowerCase() == 'utc' ||
        normalized.toLowerCase() == 'gmt') {
      return true;
    }
    try {
      tz.getLocation(normalized);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Resolves a service timezone without silently substituting UTC or device time.
  static tz.Location _serviceLocation(String timezone) {
    AppTimezone.ensureInitialized();
    final normalized = timezone.trim();
    if (normalized.isEmpty) {
      throw const FormatException('Service timezone must not be empty.');
    }
    if (normalized.toLowerCase() == 'utc' ||
        normalized.toLowerCase() == 'gmt') {
      return tz.UTC;
    }
    try {
      return tz.getLocation(normalized);
    } catch (_) {
      throw FormatException('Unknown service timezone: $normalized');
    }
  }

  static String _hhmm(int minutesOfDay) {
    final h = (minutesOfDay ~/ 60).toString().padLeft(2, '0');
    final m = (minutesOfDay % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }


  /// Full slot list for a date (available + booked), in stable time order.
  ///
  /// When [unavailablePeriods] is non-null, slots are generated from the
  /// service's `booking_time_settings` (working hours + booking duration) in
  /// [timezone] and disabled on half-open overlap. Null is not-ready; a
  /// missing/invalid schedule generates no slots. Catalogue `availableDates`
  /// is not consulted.
  static List<ServiceTimeSlot> slotsForDate(
    CondoService service,
    DateTime date, {
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
    DateTime? now,
  }) {
    // Unavailable periods are the only booking-availability source. Null means
    // not loaded; it must never be interpreted as an empty/no-blockers list.
    if (unavailablePeriods == null) return const <ServiceTimeSlot>[];
    final window = _resolveBookingWindow(service.bookingTimeSettings);
    if (window == null) return const <ServiceTimeSlot>[];
    return sortedSlots(
      generatedDailySlots(
        date,
        timezone ?? service.timezone,
        unavailablePeriods,
        openMinutes: window.openMinutes,
        closeMinutes: window.closeMinutes,
        durationMinutes: window.durationMinutes,
        now: now,
      ),
    );
  }

  /// True when the date has at least one available (not booked) slot.
  static bool hasAvailableSlots(
    CondoService service,
    DateTime date, {
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
    DateTime? now,
  }) {
    if (unavailablePeriods == null) return false;
    return slotsForDate(
      service,
      date,
      unavailablePeriods: unavailablePeriods,
      timezone: timezone,
      now: now,
    ).any((s) => s.isAvailable);
  }

  /// Sorts slots by local start time, stable for equal times.
  static List<ServiceTimeSlot> sortedSlots(Iterable<ServiceTimeSlot> slots) {
    final list = slots.toList();
    list.sort((a, b) {
      final am = slotStartMinutes(a);
      final bm = slotStartMinutes(b);
      if (am == null && bm == null) return a.id.compareTo(b.id);
      if (am == null) return 1;
      if (bm == null) return -1;
      final cmp = am.compareTo(bm);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });
    return list;
  }

  /// Whether a slot can be picked: it is available (not booked/unavailable).
  static bool slotIsSelectable(ServiceTimeSlot slot) => slot.isAvailable;

  /// Whether a calendar day may be selected.
  ///
  /// Availability affects slots, not date selection. Only past dates and
  /// out-of-month padding are disabled by callers.
  static bool isDateSelectable(
    CondoService service,
    DateTime date, {
    DateTime? now,
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
  }) {
    final day = dateOnly(date);
    final zone = timezone ?? service.timezone;
    return !isPastInTimezone(day, zone, now);
  }

  /// First date with at least one available future slot at/after today.
  ///
  /// This is deliberately separate from [isDateSelectable]: manual selection
  /// allows today/future dates with no available slots after initialization.
  static DateTime? firstSelectableDate(
    CondoService service, {
    DateTime? now,
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
    int searchDays = 120,
  }) {
    if (unavailablePeriods == null) return null;
    final zone = timezone ?? service.timezone;
    var day = todayInTimezone(zone, now);
    for (var i = 0; i < searchDays; i++) {
      if (hasAvailableSlots(
        service,
        day,
        unavailablePeriods: unavailablePeriods,
        timezone: zone,
        now: now,
      )) {
        return day;
      }
      day = day.add(const Duration(days: 1));
    }
    return null;
  }

  // --- Calendar grid -------------------------------------------------------

  /// Builds a Monday-first month grid including leading/trailing padding days.
  ///
  /// Always emits full weeks; padding days are marked [inCurrentMonth] = false
  /// and are never selectable.
  static List<ServiceCalendarDay> buildMonthCalendar(
    CondoService service,
    DateTime month, {
    DateTime? selectedDate,
    DateTime? now,
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
  }) {
    final first = firstOfMonth(month);
    final dayCount = daysInMonth(first.year, first.month);
    final leading = leadingBlanks(first);
    final zone = timezone ?? service.timezone;
    final todayDate = todayInTimezone(zone, now);
    final selectedKey = selectedDate == null ? null : dateKey(selectedDate);

    final cells = <ServiceCalendarDay>[];

    ServiceCalendarDay cell(DateTime date, bool inCurrentMonth) {
      final day = dateOnly(date);
      final key = dateKey(day);
      final isPastDay = day.isBefore(todayDate);
      final hasSlots = hasAvailableSlots(
        service,
        day,
        unavailablePeriods: unavailablePeriods,
        timezone: zone,
        now: now,
      );
      return ServiceCalendarDay(
        date: day,
        inCurrentMonth: inCurrentMonth,
        isPast: isPastDay,
        hasAvailableSlots: hasSlots,
        isSelectable: inCurrentMonth && !isPastDay,
        isSelected: selectedKey != null && key == selectedKey,
        isToday: day == todayDate,
      );
    }

    // Leading days from the previous month.
    for (var i = leading; i > 0; i--) {
      cells.add(cell(first.subtract(Duration(days: i)), false));
    }
    // Days in this month.
    for (var day = 1; day <= dayCount; day++) {
      cells.add(cell(DateTime(first.year, first.month, day), true));
    }
    // Trailing days from the next month to complete full weeks.
    while (cells.length % 7 != 0) {
      final last = cells.last.date;
      cells.add(cell(last.add(const Duration(days: 1)), false));
    }
    return cells;
  }

  // --- Time slots ----------------------------------------------------------

  /// Parses `HH:mm`, `h:mm`, `hh:mm a`, `h:mm AM/PM` into minutes of day.
  static int? parseMinutesOfDay(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;

    final twelveHour = AppTimes.parse(value);
    if (twelveHour != null) return twelveHour.hour * 60 + twelveHour.minute;

    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(value);
    if (match != null) {
      final hour = int.tryParse(match.group(1)!);
      final minute = int.tryParse(match.group(2)!);
      if (hour != null && minute != null && hour < 24 && minute < 60) {
        return hour * 60 + minute;
      }
    }
    return null;
  }

  /// Local start time-of-day in minutes for a slot, or null if unparseable.
  ///
  /// Prefers the already-localized `display_start_time` produced by the
  /// existing timezone handling, then reconstructs local time from the source
  /// fields + timezone, then falls back to parsing a raw time.
  static int? slotStartMinutes(ServiceTimeSlot slot) {
    final display = slot.displayStartTime?.trim();
    if (display != null && display.isNotEmpty) {
      final minutes = parseMinutesOfDay(display);
      if (minutes != null) return minutes;
    }
    final fromSource = _minutesFromSource(slot, slot.sourceStart);
    if (fromSource != null) return fromSource;
    return parseMinutesOfDay(slot.startTime);
  }

  /// Local end time-of-day in minutes for a slot, or null if unparseable.
  static int? slotEndMinutes(ServiceTimeSlot slot) {
    final display = slot.displayEndTime?.trim();
    if (display != null && display.isNotEmpty) {
      final minutes = parseMinutesOfDay(display);
      if (minutes != null) return minutes;
    }
    final fromSource = _minutesFromSource(slot, slot.sourceEnd);
    if (fromSource != null) return fromSource;
    return parseMinutesOfDay(slot.endTime);
  }

  static int? _minutesFromSource(ServiceTimeSlot slot, String rawTime) {
    if (rawTime.trim().isEmpty) return null;
    final sourceDate = slot.sourceDate.trim().isNotEmpty
        ? slot.sourceDate
        : '1970-01-01';
    try {
      final parsedDate = DateTime.tryParse(sourceDate) ?? DateTime(1970, 1, 1);
      final parts = rawTime.trim().split(':');
      final hour = int.tryParse(parts.first);
      final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (hour == null || minute == null) return parseMinutesOfDay(rawTime);
      final local = tz.TZDateTime(
        _serviceLocation(slot.timezone),
        parsedDate.year,
        parsedDate.month,
        parsedDate.day,
        hour,
        minute,
      );
      return local.hour * 60 + local.minute;
    } catch (_) {
      return parseMinutesOfDay(rawTime);
    }
  }

  /// Consistent 12-hour `HH:mm AM/PM` rendering of minutes-of-day.
  static String formatMinutes12(int minutesOfDay) {
    final normalized = minutesOfDay % (24 * 60);
    final hour = normalized ~/ 60;
    final minute = normalized % 60;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '${displayHour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')} $period';
  }

  /// Local start time of a slot, 12-hour with AM/PM.
  static String slotStartLabel(ServiceTimeSlot slot) {
    final minutes = slotStartMinutes(slot);
    if (minutes != null) return formatMinutes12(minutes);
    return slot.localStartTime.isNotEmpty ? slot.localStartTime : '';
  }

  /// Local end time of a slot, 12-hour with AM/PM.
  static String slotEndLabel(ServiceTimeSlot slot) {
    final minutes = slotEndMinutes(slot);
    if (minutes != null) return formatMinutes12(minutes);
    return slot.localEndTime.isNotEmpty ? slot.localEndTime : '';
  }

  /// Slot labels show only the start time; duration is communicated separately.
  static String slotLabel(ServiceTimeSlot slot) => slotStartLabel(slot);

  /// The value sent back in the booking payload (`scheduledSlot`), using the
  /// original API times, kept separate from the localized display label.
  static String bookingSlotValue(ServiceTimeSlot slot) {
    final start = slot.sourceStart.trim();
    final end = slot.sourceEnd.trim();
    if (start.isEmpty && end.isEmpty) return slotLabel(slot);
    if (end.isEmpty) return start;
    return '$start - $end';
  }

  /// Which period tab a slot belongs to, from its actual local start time.
  static ServiceTimePeriod periodForSlot(ServiceTimeSlot slot) {
    final minutes = slotStartMinutes(slot);
    return ServiceTimePeriod.fromMinutes(minutes ?? 0);
  }

  /// Booked/unavailable slots (not pickable, shown muted with strikethrough).
  static bool slotIsBooked(ServiceTimeSlot slot) => !slot.isAvailable;

  /// Slots for [period], ordered by time. Booked/unavailable slots are retained
  /// so they can be shown disabled.
  static List<ServiceTimeSlot> slotsForPeriod(
    Iterable<ServiceTimeSlot> slots,
    ServiceTimePeriod period,
  ) {
    final result = sortedSlots(slots)
        .where((s) => periodForSlot(s) == period)
        .toList();
    return result;
  }

  /// Available (non-booked) slot count for [period].
  static int availableCountForPeriod(
    Iterable<ServiceTimeSlot> slots,
    ServiceTimePeriod period,
  ) {
    return slots
        .where((s) => s.isAvailable && periodForSlot(s) == period)
        .length;
  }

  /// Total available (non-booked) slots across all periods.
  static int availableSlotCount(Iterable<ServiceTimeSlot> slots) =>
      slots.where((s) => s.isAvailable).length;

  /// Whether a previously selected slot is still valid for [service] on [date].
  static bool isSlotStillAvailable(
    CondoService service,
    DateTime date,
    int? slotId, {
    required List<UnavailablePeriod> unavailablePeriods,
    required String timezone,
    DateTime? now,
  }) {
    if (slotId == null) return false;
    final slot = slotById(
      service,
      date,
      slotId,
      unavailablePeriods: unavailablePeriods,
      timezone: timezone,
      now: now,
    );
    return slot != null && slotIsSelectable(slot);
  }

  /// Finds a slot by id among a date's currently generated slots.
  static ServiceTimeSlot? slotById(
    CondoService service,
    DateTime date,
    int? slotId, {
    List<UnavailablePeriod>? unavailablePeriods,
    String? timezone,
    DateTime? now,
  }) {
    if (slotId == null || unavailablePeriods == null) return null;
    return _firstWhereOrNull(
      slotsForDate(
        service,
        date,
        unavailablePeriods: unavailablePeriods,
        timezone: timezone,
        now: now,
      ),
      (s) => s.id == slotId,
    );
  }
}

T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T) test) {
  for (final element in items) {
    if (test(element)) return element;
  }
  return null;
}

/// Validated working hours + booking duration for one service.
class _BookingWindow {
  const _BookingWindow({
    required this.openMinutes,
    required this.closeMinutes,
    required this.durationMinutes,
  });

  final int openMinutes;
  final int closeMinutes;
  final int durationMinutes;
}
