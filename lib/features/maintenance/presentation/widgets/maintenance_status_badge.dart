import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/maintenance_request.dart';

class MaintenanceStatusBadge extends StatelessWidget {
  const MaintenanceStatusBadge({required this.status, super.key});

  final MaintenanceStatus status;

  @override
  Widget build(BuildContext context) {
    // Submitted is the pending stage of the maintenance workflow; the other
    // statuses keep their own semantic role rather than sharing one colour.
    final (label, tone) = switch (status) {
      MaintenanceStatus.submitted => ('Requested', AppStatusTone.pending),
      MaintenanceStatus.assigned => ('Assigned', AppStatusTone.assigned),
      MaintenanceStatus.inProgress => ('In Progress', AppStatusTone.inProgress),
      MaintenanceStatus.completed => ('Completed', AppStatusTone.completed),
      MaintenanceStatus.cancelled => ('Cancelled', AppStatusTone.cancelled),
    };

    return AppStatusPill(
      label: label,
      color: tone.fill,
      textColor: Colors.white,
    );
  }
}
