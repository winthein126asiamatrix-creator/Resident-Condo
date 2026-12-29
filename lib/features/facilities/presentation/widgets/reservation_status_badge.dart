import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_reservation_status.dart';

/// Status badge for a facility reservation.
///
/// Each status carries an icon and a word as well as a colour, so the state is
/// still readable without relying on colour alone.
class ReservationStatusBadge extends StatelessWidget {
  const ReservationStatusBadge({
    required this.reservation,
    this.dense = false,
    super.key,
  });

  final FacilityReservation reservation;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final status = FacilityReservationStatus.fromLabel(reservation.status);
    final (label, tone, icon) = switch (status) {
      FacilityReservationStatus.approved => (
        'Approved',
        AppStatusTone.approved,
        Icons.check_circle_rounded,
      ),
      FacilityReservationStatus.pending => (
        'Pending',
        AppStatusTone.pending,
        Icons.schedule_rounded,
      ),
      FacilityReservationStatus.rejected => (
        'Rejected',
        AppStatusTone.rejected,
        Icons.block_rounded,
      ),
      FacilityReservationStatus.cancelled => (
        'Cancelled',
        AppStatusTone.cancelled,
        Icons.cancel_rounded,
      ),
      FacilityReservationStatus.completed => (
        'Completed',
        AppStatusTone.completed,
        Icons.task_alt_rounded,
      ),
      FacilityReservationStatus.upcoming => (
        'Upcoming',
        AppStatusTone.scheduled,
        Icons.event_rounded,
      ),
      // An unknown value from a backend is shown verbatim rather than hidden.
      FacilityReservationStatus.other => (
        reservation.status,
        AppStatusTone.neutral,
        Icons.help_outline_rounded,
      ),
    };

    return AppStatusPill(
      label: label,
      color: tone.fill,
      textColor: Colors.white,
      icon: icon,
      dense: dense,
    );
  }
}
