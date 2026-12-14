import 'package:flutter/widgets.dart';

import '../../../../core/widgets/app_step_progress.dart';
import '../../domain/entities/maintenance_request.dart';

/// Maps a maintenance request's workflow onto the shared vertical progress UI.
///
/// The mapping stays maintenance-specific: the happy path, progress-history
/// precedence, workflow timestamp fallbacks, and the cancelled terminal state
/// all live here. The shared widget only renders what it is given.
class MaintenanceProgressTimeline extends StatelessWidget {
  const MaintenanceProgressTimeline({required this.request, super.key});

  final MaintenanceRequest request;

  /// The happy path, in order. Cancelled is a terminal alternative rather than
  /// a fifth step, so it is never appended after Completed.
  static const List<MaintenanceStatus> _happyPath = <MaintenanceStatus>[
    MaintenanceStatus.submitted,
    MaintenanceStatus.assigned,
    MaintenanceStatus.inProgress,
    MaintenanceStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final status = request.status;
    final cancelled = status == MaintenanceStatus.cancelled;

    // The current status owns the step the user sees; history supplies the
    // date and time shown beside each status. The cancelled entry is kept
    // aside because cancellation is rendered as its own terminal state.
    MaintenanceProgressEntry? cancelledEntry;
    final history = <MaintenanceStatus, MaintenanceProgressEntry>{};
    for (final entry in request.progressHistory) {
      if (entry.status == MaintenanceStatus.cancelled) {
        cancelledEntry = entry;
      } else {
        history[entry.status] = entry;
      }
    }

    // `-1` leaves every happy-path step upcoming for a cancelled request.
    final currentIndex = cancelled ? -1 : _indexFor(status);

    return AppProgressTimeline(
      title: 'Request progress',
      currentIndex: currentIndex,
      steps: [
        for (var index = 0; index < _happyPath.length; index++)
          AppProgressStep(
            title: _happyPath[index].label,
            // A cancelled request has no reached happy-path step, so dated
            // subtitles would imply progress that did not happen.
            subtitle: cancelled
                ? null
                : _subtitleFor(_happyPath[index], history[_happyPath[index]]),
          ),
      ],
      terminal: cancelled
          ? AppProgressTerminal(
              label: MaintenanceStatus.cancelled.label,
              subtitle:
                  cancelledEntry?.occurredAtDisplay ??
                  request.statusTimestampDisplay(MaintenanceStatus.cancelled),
            )
          : null,
    );
  }

  static int _indexFor(MaintenanceStatus status) {
    final index = _happyPath.indexOf(status);
    // An unexpected value renders the first step instead of throwing.
    return index < 0 ? 0 : index;
  }

  String? _subtitleFor(
    MaintenanceStatus step,
    MaintenanceProgressEntry? entry,
  ) {
    // Prefer the progress history, then fall back to the workflow fields a
    // list response carries (`created_at`, `assigned_at`, ...). A missing or
    // unparseable timestamp leaves the line empty instead of guessing.
    final occurredAt =
        entry?.occurredAtDisplay ?? request.statusTimestampDisplay(step);
    if (occurredAt != null) return occurredAt;

    final note = entry?.note?.trim();
    if (note != null && note.isNotEmpty) return note;
    return null;
  }
}
