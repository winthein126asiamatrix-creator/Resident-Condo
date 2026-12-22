import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import 'app_timezone.dart';
import 'condo_time.dart';

/// Wall-clock rules for Visitor and Guest Parking schedules.
///
/// Every comparison is made in the condo display timezone (Asia/Yangon).
/// A UTC API instant is never compared directly with a picked wall-clock
/// value, and the device's local timezone is never used.
abstract final class VisitScheduleRules {
  static tz.Location get _location =>
      AppTimezone.locationFor(condoDisplayTimeZone);

  /// The current instant as an Asia/Yangon wall clock.
  static tz.TZDateTime nowInCondo([DateTime? now]) =>
      tz.TZDateTime.from((now ?? DateTime.now()).toUtc(), _location);

  /// Today's calendar date in the condo timezone.
  static DateTime todayInCondo([DateTime? now]) {
    final value = nowInCondo(now);
    return DateTime(value.year, value.month, value.day);
  }

  /// A picked date/time read as an Asia/Yangon wall clock.
  static tz.TZDateTime? wallClock(DateTime? date, TimeOfDay? time) {
    if (date == null || time == null) return null;
    return tz.TZDateTime(
      _location,
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
  }

  /// The UTC instant sent to the API for a picked wall-clock value.
  static DateTime? toUtc(DateTime? date, TimeOfDay? time) {
    if (date == null || time == null) return null;
    return AppTimezone.toUtcDateTime(
      date: wireDate(date),
      time:
          '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}',
      timeZone: condoDisplayTimeZone,
    );
  }

  /// First validation error for the arrival, or null.
  static String? validateArrival({
    DateTime? date,
    TimeOfDay? time,
    DateTime? now,
  }) {
    if (date == null || time == null) {
      return 'Select arrival date and time.';
    }
    if (dateOnly(date).isBefore(todayInCondo(now))) {
      return 'Arrival date cannot be in the past.';
    }
    final instant = wallClock(date, time)!;
    if (instant.isBefore(nowInCondo(now))) {
      return 'Arrival time cannot be in the past.';
    }
    return null;
  }

  /// First validation error for the expected departure, or null.
  static String? validateDeparture({
    DateTime? arrivalDate,
    TimeOfDay? arrivalTime,
    DateTime? departureDate,
    TimeOfDay? departureTime,
    DateTime? now,
  }) {
    if (departureDate == null || departureTime == null) {
      return 'Select expected departure date and time.';
    }
    if (dateOnly(departureDate).isBefore(todayInCondo(now))) {
      return 'Departure date cannot be in the past.';
    }
    final departure = wallClock(departureDate, departureTime)!;
    final arrival = wallClock(arrivalDate, arrivalTime);
    if (arrival != null) {
      if (!departure.isAfter(arrival)) {
        return 'Expected departure must be after arrival.';
      }
    } else if (departure.isBefore(nowInCondo(now))) {
      return 'Departure time cannot be in the past.';
    }
    return null;
  }

  /// True when [instant] is strictly before the current condo time.
  ///
  /// Both values are compared as Asia/Yangon wall clocks, so a UTC API
  /// timestamp and the device clock are never compared directly.
  static bool hasPassed(DateTime instant, {DateTime? now}) {
    final target = tz.TZDateTime.from(instant.toUtc(), _location);
    return nowInCondo(now).isAfter(target);
  }

  /// The later of [first] and [second], ignoring the time of day.
  static DateTime laterDate(DateTime first, DateTime? second) {
    final a = dateOnly(first);
    if (second == null) return a;
    final b = dateOnly(second);
    return b.isAfter(a) ? b : a;
  }

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String wireDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
