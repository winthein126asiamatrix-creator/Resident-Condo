import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/visitor_display_status.dart';

/// Solid semantic fill for a resident-facing Visitor status.
Color visitorStatusColor(
  BuildContext context,
  VisitorDisplayStatus status,
) {
  return switch (status.kind) {
    VisitorDisplayStatusKind.upcoming => AppStatusTone.scheduled.fill,
    VisitorDisplayStatusKind.checkedIn => AppStatusTone.active.fill,
    VisitorDisplayStatusKind.overdue => AppStatusTone.overdue.fill,
    VisitorDisplayStatusKind.expired => AppStatusTone.expired.fill,
    VisitorDisplayStatusKind.checkedOut => AppStatusTone.checkedOut.fill,
    VisitorDisplayStatusKind.cancelled => AppStatusTone.cancelled.fill,
    VisitorDisplayStatusKind.draft => AppStatusTone.neutral.fill,
    VisitorDisplayStatusKind.unknown ||
    VisitorDisplayStatusKind.other ||
    VisitorDisplayStatusKind.hidden =>
      AppStatusTone.neutral.fill,
  };
}

/// Status pill for a Visitor.
///
/// Renders nothing when the display rule hides the backend state (currently
/// `submitted` before its visit ends).
class VisitorStatusBadge extends StatelessWidget {
  const VisitorStatusBadge({
    required this.status,
    this.dense = false,
    super.key,
  });

  final VisitorDisplayStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final label = status.label;
    if (label == null) return const SizedBox.shrink();
    return AppStatusPill(
      label: label,
      color: visitorStatusColor(context, status),
      textColor: Colors.white,
      dense: dense,
    );
  }
}
