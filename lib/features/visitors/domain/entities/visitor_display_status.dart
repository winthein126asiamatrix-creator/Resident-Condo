import '../../../../core/utils/backend_state.dart';
import '../../../../core/utils/visit_schedule_rules.dart';
import 'parking_visitor.dart';

/// What the resident sees for a Visitor status.
///
/// This is deliberately separate from [VisitorSummary.stateValue]: the raw
/// backend state is never changed, and the display never invents a state the
/// backend did not report.
enum VisitorDisplayStatusKind {
  hidden,
  upcoming,
  checkedIn,
  overdue,
  expired,
  checkedOut,
  cancelled,
  draft,
  unknown,
  other,
}

class VisitorDisplayStatus {
  const VisitorDisplayStatus._({
    required this.kind,
    required this.rawState,
    this.label,
  });

  final VisitorDisplayStatusKind kind;

  /// The untouched backend state.
  final String rawState;

  /// Resident-facing label, or null when no badge should be shown.
  final String? label;

  bool get showBadge => label != null;

  /// Maps the backend state and the available visit evidence to a badge.
  ///
  /// [hasCheckInOutEvidence] is true only when the response actually carries
  /// check-in/check-out fields (the nested parking request in Visitor Detail).
  /// List responses have no such fields, so they never derive Expired or
  /// Checked out from missing evidence.
  static VisitorDisplayStatus resolve(
    VisitorSummary visitor, {
    required DateTime now,
    DateTime? checkIn,
    DateTime? checkOut,
    bool hasCheckInOutEvidence = false,
  }) {
    final raw = visitor.stateValue.trim().toLowerCase();
    if (isCancelledState(raw)) {
      return VisitorDisplayStatus._(
        kind: VisitorDisplayStatusKind.cancelled,
        rawState: visitor.stateValue,
        label: 'Cancelled',
      );
    }
    final isKnownLifecycle =
        raw.isEmpty || raw == 'draft' || raw == 'submitted';
    if (!isKnownLifecycle) {
      // new, confirmed, checked_out and any future value keep the backend's
      // own label. They are never relabelled as Confirmed or Expired.
      return VisitorDisplayStatus._(
        kind: VisitorDisplayStatusKind.other,
        rawState: visitor.stateValue,
        label: visitor.stateLabel,
      );
    }

    // A present check-out timestamp is conclusive on its own, even if the
    // check-in field was omitted from a partial response.
    if (checkOut != null) {
      return VisitorDisplayStatus._(
        kind: VisitorDisplayStatusKind.checkedOut,
        rawState: visitor.stateValue,
        label: 'Checked out',
      );
    }
    if (hasCheckInOutEvidence) {
      final departure = visitor.visitTo;
      final pastDeparture =
          departure != null &&
          VisitScheduleRules.hasPassed(departure, now: now);
      if (pastDeparture) {
        return VisitorDisplayStatus._(
          kind: checkIn != null
              ? VisitorDisplayStatusKind.overdue
              : VisitorDisplayStatusKind.expired,
          rawState: visitor.stateValue,
          label: checkIn != null ? 'Overdue' : 'Expired',
        );
      }
      if (checkIn != null) {
        return VisitorDisplayStatus._(
          kind: VisitorDisplayStatusKind.checkedIn,
          rawState: visitor.stateValue,
          label: 'Checked in',
        );
      }
      final arrival = visitor.visitFrom;
      if (arrival != null && now.toUtc().isBefore(arrival.toUtc())) {
        return VisitorDisplayStatus._(
          kind: VisitorDisplayStatusKind.upcoming,
          rawState: visitor.stateValue,
          label: 'Upcoming',
        );
      }
    }

    if (raw == 'draft') {
      return VisitorDisplayStatus._(
        kind: VisitorDisplayStatusKind.draft,
        rawState: visitor.stateValue,
        label: 'Draft',
      );
    }
    if (raw.isEmpty) {
      return VisitorDisplayStatus._(
        kind: VisitorDisplayStatusKind.unknown,
        rawState: visitor.stateValue,
        label: 'Unknown',
      );
    }
    // Submitted stays hidden. Without completion evidence it must never be
    // turned into Expired or Checked out on a list card.
    return VisitorDisplayStatus._(
      kind: VisitorDisplayStatusKind.hidden,
      rawState: visitor.stateValue,
    );
  }
}
