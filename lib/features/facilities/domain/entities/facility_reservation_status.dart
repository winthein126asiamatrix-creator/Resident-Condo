import '../../../../core/utils/app_dates.dart';
import 'facility.dart';

/// Statuses the reservation flow understands.
///
/// The repository stores the status as a plain string so a backend can add its
/// own values without a schema change; this is the app's reading of them, and
/// [fromLabel] keeps an unrecognised value from breaking the UI.
enum FacilityReservationStatus {
  approved,
  pending,
  rejected,
  cancelled,
  completed,
  upcoming,
  other;

  static FacilityReservationStatus fromLabel(String value) {
    return switch (value.trim().toLowerCase()) {
      'approved' || 'confirmed' => FacilityReservationStatus.approved,
      'pending' => FacilityReservationStatus.pending,
      'rejected' => FacilityReservationStatus.rejected,
      'cancelled' || 'canceled' => FacilityReservationStatus.cancelled,
      'completed' => FacilityReservationStatus.completed,
      'upcoming' => FacilityReservationStatus.upcoming,
      _ => FacilityReservationStatus.other,
    };
  }

  /// Whether the reservation is already finished and belongs in Past.
  bool get isPast =>
      this == FacilityReservationStatus.completed ||
      this == FacilityReservationStatus.cancelled ||
      this == FacilityReservationStatus.rejected;
}

/// Absolute start instant of a reservation, normalised to UTC for sorting.
///
/// Reads the RFC 3339 `start_at` instant with its explicit offset instead of
/// parsing a display label or using the device's timezone. Records without a
/// usable instant sort at the start of the list without hiding the record.
DateTime reservationStart(FacilityReservation reservation) =>
    _parseInstant(reservation.startAt) ??
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// True once the start instant has passed, or when the status is already
/// finished. The comparison is between absolute instants and never uses the
/// device timezone.
bool isReservationPast(FacilityReservation reservation, {DateTime? now}) {
  if (FacilityReservationStatus.fromLabel(reservation.status).isPast) {
    return true;
  }
  final start = _parseInstant(reservation.startAt);
  if (start == null) return false;
  return !start.isAfter((now ?? DateTime.now()).toUtc());
}

final RegExp _instantPattern = RegExp(
  r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})$',
);

DateTime? _parseInstant(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty || !_instantPattern.hasMatch(text)) return null;
  return DateTime.tryParse(text)?.toUtc();
}

/// Kept for callers that still need a calendar date from a reservation.
DateTime reservationDate(FacilityReservation reservation) =>
    AppDates.parse(reservation.date);
