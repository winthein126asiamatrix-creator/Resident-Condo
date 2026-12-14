import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/widgets/app_step_progress.dart';
import 'package:test/features/services/domain/entities/condo_service.dart';
import 'package:test/features/services/presentation/widgets/service_progress_timeline.dart';

ServiceRequest _request(ServiceRequestStatus status) {
  return ServiceRequest(
    id: 'svc-1',
    serviceId: 'rbt_1',
    serviceName: 'Deep clean',
    scheduledDate: '2026-12-01',
    scheduledSlot: '09:00 - 11:00',
    status: status,
    price: 100,
    requestedOn: 'Nov 20, 2026',
    provider: 'Clean Co',
  );
}

Future<AppProgressTimeline> _pump(
  WidgetTester tester,
  ServiceRequest request,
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
            child: ServiceProgressTimeline(request: request),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.widget<AppProgressTimeline>(find.byType(AppProgressTimeline));
}

void main() {
  const expectedIndices = <ServiceRequestStatus, int>{
    ServiceRequestStatus.requested: 0,
    ServiceRequestStatus.scheduled: 1,
    ServiceRequestStatus.inProgress: 2,
    ServiceRequestStatus.completed: 3,
  };

  for (final entry in expectedIndices.entries) {
    testWidgets('${entry.key.name} maps to step ${entry.value}', (
      tester,
    ) async {
      final timeline = await _pump(tester, _request(entry.key));

      expect(timeline.currentIndex, entry.value);
      expect(timeline.terminal, isNull);
    });
  }

  testWidgets('cancelled renders a terminal notice', (tester) async {
    final timeline = await _pump(
      tester,
      _request(ServiceRequestStatus.cancelled),
    );

    expect(timeline.currentIndex, -1);
    expect(timeline.terminal?.label, 'Cancelled');
    expect(timeline.terminal?.subtitle, isNull);
  });

  testWidgets('no timestamp is fabricated for any service status', (
    tester,
  ) async {
    for (final status in ServiceRequestStatus.values) {
      final timeline = await _pump(tester, _request(status));

      expect(
        timeline.steps.every((step) => step.subtitle == null),
        isTrue,
        reason: 'The service API provides no per-status timestamps.',
      );
    }
  });
}
