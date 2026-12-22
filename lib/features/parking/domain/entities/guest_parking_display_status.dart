import '../../../../core/utils/backend_state.dart';
import '../../../../core/utils/visit_schedule_rules.dart';
import 'guest_parking_request.dart';

/// Resident-facing status for a Guest Parking request.
///
/// Derived from the backend state plus the actual timestamps. It never
/// replaces or mutates [GuestParkingRequestSummary.stateValue].
enum GuestParkingDisplayStatusKind {
  upcoming,
  checkedIn,
  overdue,
  expired,
  checkedOut,
  cancelled,
  rejected,
  invoiced,
  other,
  unknown,
}

class GuestParkingDisplayStatus {
  const GuestParkingDisplayStatus._({
    required this.kind,
    required this.rawState,
    required this.label,
  });

  final GuestParkingDisplayStatusKind kind;
  final String rawState;
  final String label;

  /// Full derivation for a list row or detail response.
  static GuestParkingDisplayStatus resolve(
    GuestParkingRequestSummary request, {
    required DateTime now,
  }) {
    final raw = request.stateValue.trim().toLowerCase();
    if (isCancelledState(raw)) {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.cancelled,
        rawState: request.stateValue,
        label: 'Cancelled',
      );
    }
    if (raw == 'rejected') {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.rejected,
        rawState: request.stateValue,
        label: 'Rejected',
      );
    }
    if (request.checkOut != null) {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.checkedOut,
        rawState: request.stateValue,
        label: 'Checked out',
      );
    }
    if (raw == 'expired') {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.expired,
        rawState: request.stateValue,
        label: 'Expired',
      );
    }
    if (raw == 'invoiced') {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.invoiced,
        rawState: request.stateValue,
        label: 'Invoiced',
      );
    }

    final departure = request.visitTo;
    if (departure != null && VisitScheduleRules.hasPassed(departure, now: now)) {
      return GuestParkingDisplayStatus._(
        kind: request.checkIn != null
            ? GuestParkingDisplayStatusKind.overdue
            : GuestParkingDisplayStatusKind.expired,
        rawState: request.stateValue,
        label: request.checkIn != null ? 'Overdue' : 'Expired',
      );
    }
    if (request.checkIn != null) {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.checkedIn,
        rawState: request.stateValue,
        label: 'Checked in',
      );
    }
    final arrival = request.visitFrom;
    if (arrival != null && now.toUtc().isBefore(arrival.toUtc())) {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.upcoming,
        rawState: request.stateValue,
        label: 'Upcoming',
      );
    }

    return GuestParkingDisplayStatus.fromRawState(request.stateValue);
  }

  /// Raw-state-only mapping for contexts without timestamps (for example the
  /// registration success sheet).
  factory GuestParkingDisplayStatus.fromRawState(String stateValue) {
    final raw = stateValue.trim().toLowerCase();
    final parsed = GuestParkingRequestStateX.parse(raw);
    if (isCancelledState(raw)) {
      return GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.cancelled,
        rawState: stateValue,
        label: 'Cancelled',
      );
    }
    return switch (parsed) {
      GuestParkingRequestState.expired => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.expired,
        rawState: stateValue,
        label: 'Expired',
      ),
      GuestParkingRequestState.rejected => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.rejected,
        rawState: stateValue,
        label: 'Rejected',
      ),
      GuestParkingRequestState.invoiced => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.invoiced,
        rawState: stateValue,
        label: 'Invoiced',
      ),
      GuestParkingRequestState.allocated => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.other,
        rawState: stateValue,
        label: 'Allocated',
      ),
      GuestParkingRequestState.cancel => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.cancelled,
        rawState: stateValue,
        label: 'Cancelled',
      ),
      GuestParkingRequestState.unknown => GuestParkingDisplayStatus._(
        kind: GuestParkingDisplayStatusKind.unknown,
        rawState: stateValue,
        label: 'Unknown',
      ),
    };
  }
}
