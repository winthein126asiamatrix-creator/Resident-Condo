import 'package:flutter/widgets.dart';

import '../../../../core/widgets/app_step_progress.dart';
import '../../domain/entities/condo_service.dart';

/// Maps a condo service request's status onto the shared vertical progress UI.
///
/// The service API exposes the request status and its requested-on timestamp,
/// but no per-status timestamps. No subtitle is fabricated: the shared widget
/// renders the same timeline without dates until the backend provides them.
class ServiceProgressTimeline extends StatelessWidget {
  const ServiceProgressTimeline({required this.request, super.key});

  final ServiceRequest request;

  static const List<ServiceRequestStatus> _steps = [
    ServiceRequestStatus.requested,
    ServiceRequestStatus.scheduled,
    ServiceRequestStatus.inProgress,
    ServiceRequestStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final cancelled = request.status == ServiceRequestStatus.cancelled;
    final index = _steps.indexOf(request.status);

    return AppProgressTimeline(
      title: 'Request progress',
      // A cancelled request has no reached happy-path step. An unexpected
      // status falls back to the first step instead of rendering everything
      // as upcoming.
      currentIndex: cancelled ? -1 : (index < 0 ? 0 : index),
      steps: [
        for (final status in _steps) AppProgressStep(title: status.label),
      ],
      terminal: cancelled
          ? AppProgressTerminal(label: ServiceRequestStatus.cancelled.label)
          : null,
    );
  }
}
