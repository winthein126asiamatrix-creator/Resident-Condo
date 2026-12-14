import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/widgets/app_step_progress.dart';
import 'package:test/features/maintenance/domain/entities/maintenance_request.dart';
import 'package:test/features/maintenance/presentation/widgets/maintenance_progress_timeline.dart';

MaintenanceRequest _request({
  MaintenanceStatus status = MaintenanceStatus.submitted,
  List<MaintenanceProgressEntry> progressHistory =
      const <MaintenanceProgressEntry>[],
  String createdAt = '2026-11-01T09:00:00Z',
  String? assignedAt,
  String? inProgressAt,
  String? completedAt,
  String? cancelledAt,
}) {
  return MaintenanceRequest(
    id: 'req-1',
    title: 'Leaking tap',
    categoryCode: 'plumbing',
    categoryLabel: 'Plumbing',
    description: 'The kitchen tap is leaking.',
    location: 'Kitchen',
    priority: MaintenancePriority.high,
    status: status,
    createdAt: createdAt,
    preferredDate: '2026-12-01',
    preferredTime: '09:00',
    assignedAt: assignedAt,
    inProgressAt: inProgressAt,
    completedAt: completedAt,
    cancelledAt: cancelledAt,
    progressHistory: progressHistory,
  );
}

Future<AppProgressTimeline> _pump(
  WidgetTester tester,
  MaintenanceRequest request,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MaintenanceProgressTimeline(request: request),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.widget<AppProgressTimeline>(find.byType(AppProgressTimeline));
}

void main() {
  testWidgets('progress history supplies the step timestamps', (tester) async {
    final history = <MaintenanceProgressEntry>[
      const MaintenanceProgressEntry(
        status: MaintenanceStatus.submitted,
        createdAt: '2026-11-01T09:00:00Z',
      ),
      const MaintenanceProgressEntry(
        status: MaintenanceStatus.assigned,
        createdAt: '2026-11-02T10:00:00Z',
      ),
      const MaintenanceProgressEntry(
        status: MaintenanceStatus.inProgress,
        createdAt: '2026-11-03T11:00:00Z',
      ),
    ];

    final timeline = await _pump(
      tester,
      _request(status: MaintenanceStatus.inProgress, progressHistory: history),
    );

    expect(timeline.currentIndex, 2);
    expect(timeline.steps[0].subtitle, history[0].occurredAtDisplay);
    expect(timeline.steps[1].subtitle, history[1].occurredAtDisplay);
    expect(timeline.steps[2].subtitle, history[2].occurredAtDisplay);
    expect(timeline.steps[3].subtitle, isNull);
    expect(timeline.terminal, isNull);
  });

  testWidgets('workflow fields are the fallback when history is missing', (
    tester,
  ) async {
    final request = _request(
      status: MaintenanceStatus.assigned,
      assignedAt: '2026-11-02T10:00:00Z',
    );

    final timeline = await _pump(tester, request);

    expect(
      timeline.steps[1].subtitle,
      request.statusTimestampDisplay(MaintenanceStatus.assigned),
    );
  });

  testWidgets('a history note is shown when there is no timestamp', (
    tester,
  ) async {
    final timeline = await _pump(
      tester,
      _request(
        status: MaintenanceStatus.assigned,
        progressHistory: const <MaintenanceProgressEntry>[
          MaintenanceProgressEntry(
            status: MaintenanceStatus.assigned,
            note: 'Part on order',
          ),
        ],
      ),
    );

    expect(timeline.steps[1].subtitle, 'Part on order');
  });

  testWidgets('cancelled shows a terminal notice and no step dates', (
    tester,
  ) async {
    const cancelledEntry = MaintenanceProgressEntry(
      status: MaintenanceStatus.cancelled,
      note: 'No longer needed',
      createdAt: '2026-11-04T12:00:00Z',
    );

    final timeline = await _pump(
      tester,
      _request(
        status: MaintenanceStatus.cancelled,
        cancelledAt: '2026-11-04T12:00:00Z',
        progressHistory: const <MaintenanceProgressEntry>[
          MaintenanceProgressEntry(
            status: MaintenanceStatus.assigned,
            createdAt: '2026-11-02T10:00:00Z',
          ),
          cancelledEntry,
        ],
      ),
    );

    expect(timeline.currentIndex, -1);
    expect(
      timeline.steps.every((step) => step.subtitle == null),
      isTrue,
      reason: 'A cancelled request has no reached happy-path step.',
    );
    expect(timeline.terminal?.label, 'Cancelled');
    expect(timeline.terminal?.subtitle, cancelledEntry.occurredAtDisplay);
  });

  testWidgets('cancelled falls back to the cancelled workflow timestamp', (
    tester,
  ) async {
    final request = _request(
      status: MaintenanceStatus.cancelled,
      cancelledAt: '2026-11-04T12:00:00Z',
    );

    final timeline = await _pump(tester, request);

    expect(timeline.currentIndex, -1);
    expect(
      timeline.terminal?.subtitle,
      request.statusTimestampDisplay(MaintenanceStatus.cancelled),
    );
  });

  testWidgets('completed keeps the final step as current', (tester) async {
    final timeline = await _pump(
      tester,
      _request(status: MaintenanceStatus.completed),
    );

    expect(timeline.currentIndex, 3);
  });
}
