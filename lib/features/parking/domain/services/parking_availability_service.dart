import '../entities/guest_parking_reservation.dart';
import '../entities/parking.dart';

/// Pure availability rules for Guest Vehicle Parking.
///
/// The service is intentionally free of I/O so the rules can be unit tested
/// deterministically. It is used by the local data source and (once the
/// backend contract exists) by a remote data source; the backend remains the
/// authoritative enforcement point.
class ParkingAvailabilityService {
  const ParkingAvailabilityService();

  /// Sentinel used as the end of an occupancy that has not ended yet.
  static final DateTime kMaxInstant = DateTime(9999, 12, 31);

  /// Returns one [ParkingAvailabilityEntry] per space for the half-open
  /// requested range `[start, end)`.
  ///
  /// Throws `ArgumentError` when the range is not positive.
  List<ParkingAvailabilityEntry> checkAvailability({
    required List<ParkingSpace> spaces,
    required List<GuestParkingReservation> reservations,
    required DateTime start,
    required DateTime end,
  }) {
    if (!start.isBefore(end)) {
      throw ArgumentError('Availability range must have a positive duration.');
    }
    final entries = <ParkingAvailabilityEntry>[];
    for (final space in spaces) {
      final available = _isAvailableForRange(
        space: space,
        reservations: reservations,
        start: start,
        end: end,
      );
      entries.add(
        ParkingAvailabilityEntry(
          space: space,
          isAvailable: available,
          unavailableReason: available
              ? null
              : _unavailableReason(space, reservations, start, end),
        ),
      );
    }
    return entries;
  }

  /// Whether [space] can host a guest reservation for `[start, end)`.
  bool isSpotAvailableForRange({
    required ParkingSpace space,
    required List<GuestParkingReservation> reservations,
    required DateTime start,
    required DateTime end,
  }) {
    if (!space.isActive || space.status == ParkingStatus.blocked) {
      return false;
    }
    if (!space.isGuestBookable) {
      return false;
    }
    return !_hasBlockingReservation(
      space: space,
      reservations: reservations,
      start: start,
      end: end,
    );
  }

  bool _hasBlockingReservation({
    required ParkingSpace space,
    required List<GuestParkingReservation> reservations,
    required DateTime start,
    required DateTime end,
  }) {
    for (final reservation in reservations) {
      if (reservation.spotId != space.id) continue;
      if (_overlapsRequestedRange(
        reservation: reservation,
        start: start,
        end: end,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Whether [reservation] blocks any part of `[start, end)`.
  ///
  /// - Resolved reservations (checked out, cancelled, no-show) never block.
  /// - A `reserved` reservation blocks from its arrival until it is
  ///   explicitly resolved (cancelled or no-show). The expected departure
  ///   never releases it on its own.
  /// - A checked-in reservation blocks from its actual check-in until the
  ///   actual check-out (or indefinitely while checked in).
  static bool _overlapsRequestedRange({
    required GuestParkingReservation reservation,
    required DateTime start,
    required DateTime end,
  }) {
    if (reservation.isResolved) return false;
    DateTime blockStart;
    DateTime blockEnd;
    if (reservation.status == GuestParkingReservationStatus.checkedIn) {
      blockStart = reservation.checkedInAt ?? reservation.arrivalAt;
      blockEnd = reservation.checkedOutAt ?? kMaxInstant;
    } else if (reservation.status == GuestParkingReservationStatus.reserved) {
      blockStart = reservation.arrivalAt;
      blockEnd = kMaxInstant;
    } else {
      // Defensive: unknown status never blocks.
      return false;
    }
    return start.isBefore(blockEnd) && blockStart.isBefore(end);
  }

  bool _isAvailableForRange({
    required ParkingSpace space,
    required List<GuestParkingReservation> reservations,
    required DateTime start,
    required DateTime end,
  }) {
    if (!space.isActive) return false;
    if (space.status == ParkingStatus.blocked) return false;
    if (!space.isGuestBookable) return false;
    return !_hasBlockingReservation(
      space: space,
      reservations: reservations,
      start: start,
      end: end,
    );
  }

  String? _unavailableReason(
    ParkingSpace space,
    List<GuestParkingReservation> reservations,
    DateTime start,
    DateTime end,
  ) {
    if (!space.isActive) return 'inactive';
    if (space.status == ParkingStatus.blocked) return 'blocked';
    if (!space.isGuestBookable) return 'not guest-bookable';
    for (final reservation in reservations) {
      if (reservation.spotId == space.id &&
          _overlapsRequestedRange(
            reservation: reservation,
            start: start,
            end: end,
          )) {
        if (reservation.status == GuestParkingReservationStatus.checkedIn) {
          return 'occupied';
        }
        return 'reserved';
      }
    }
    return 'unavailable';
  }
}
