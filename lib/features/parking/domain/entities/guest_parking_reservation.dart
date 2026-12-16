import 'parking.dart';

/// Lifecycle of a Guest Vehicle Parking reservation.
///
/// There is deliberately no `pending` / `approved` / `rejected` stage:
/// a reservation is immediately confirmed when created.
enum GuestParkingReservationStatus {
  reserved,
  checkedIn,
  checkedOut,
  cancelled,
  noShow,
}

extension GuestParkingReservationStatusLabel on GuestParkingReservationStatus {
  String get label {
    switch (this) {
      case GuestParkingReservationStatus.reserved:
        return 'Reserved';
      case GuestParkingReservationStatus.checkedIn:
        return 'Checked in';
      case GuestParkingReservationStatus.checkedOut:
        return 'Checked out';
      case GuestParkingReservationStatus.cancelled:
        return 'Cancelled';
      case GuestParkingReservationStatus.noShow:
        return 'No-show';
    }
  }
}

/// A single guest vehicle parking registration.
///
/// One registration always represents one visitor, one vehicle and one
/// parking spot.
class GuestParkingReservation {
  const GuestParkingReservation({
    required this.id,
    required this.visitorName,
    required this.phone,
    required this.vehicleMake,
    required this.licensePlate,
    required this.spotId,
    required this.spotLabel,
    required this.arrivalAt,
    required this.expectedDepartureAt,
    required this.status,
    this.vehicleColour,
    this.checkedInAt,
    this.checkedOutAt,
    this.cancelledAt,
    this.noShowAt,
    required this.createdAt,
  });

  final String id;
  final String visitorName;
  final String phone;
  final String vehicleMake;

  /// Optional vehicle colour.
  final String? vehicleColour;
  final String licensePlate;
  final String spotId;
  final String spotLabel;

  /// Expected arrival (absolute instant).
  final DateTime arrivalAt;

  /// Expected departure (absolute instant).
  final DateTime expectedDepartureAt;

  final GuestParkingReservationStatus status;

  /// Actual check-in time, set by the Admin Panel.
  final DateTime? checkedInAt;

  /// Actual check-out time, set by the Admin Panel.
  final DateTime? checkedOutAt;
  final DateTime? cancelledAt;
  final DateTime? noShowAt;
  final DateTime createdAt;

  /// A checked-in reservation without check-out keeps occupying the spot.
  bool get isOccupied =>
      status == GuestParkingReservationStatus.checkedIn && checkedOutAt == null;

  /// Derived display state only: the expected departure passing does not
  /// release a spot.
  bool get isOverdue =>
      (status == GuestParkingReservationStatus.reserved ||
          status == GuestParkingReservationStatus.checkedIn) &&
      DateTime.now().toUtc().isAfter(expectedDepartureAt);

  bool get isResolved =>
      status == GuestParkingReservationStatus.checkedOut ||
      status == GuestParkingReservationStatus.cancelled ||
      status == GuestParkingReservationStatus.noShow;
}

/// Per-spot answer for one requested availability range.
class ParkingAvailabilityEntry {
  const ParkingAvailabilityEntry({
    required this.space,
    required this.isAvailable,
    this.unavailableReason,
  });

  final ParkingSpace space;
  final bool isAvailable;

  /// Present only when [isAvailable] is false.
  final String? unavailableReason;
}
