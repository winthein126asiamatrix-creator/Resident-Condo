import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/features/visitors/domain/entities/parking_visitor.dart';
import 'package:test/features/visitors/domain/entities/visitor_display_status.dart';
import 'package:test/features/visitors/presentation/widgets/visitor_status_badge.dart';

Future<void> pumpStatus(
  WidgetTester tester,
  VisitorDisplayStatus status,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        home: Scaffold(body: Center(child: VisitorStatusBadge(status: status))),
      ),
    ),
  );
}

VisitorDisplayStatus resolve(
  VisitorSummary visitor, {
  required DateTime now,
  DateTime? checkIn,
  DateTime? checkOut,
  bool hasEvidence = true,
}) {
  return VisitorDisplayStatus.resolve(
    visitor,
    now: now,
    checkIn: checkIn,
    checkOut: checkOut,
    hasCheckInOutEvidence: hasEvidence,
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 22, 3, 30);
  final future = now.add(const Duration(hours: 2));
  final past = now.subtract(const Duration(hours: 2));

  testWidgets('every visible Visitor status renders white text', (
    tester,
  ) async {
    final statuses = <VisitorDisplayStatus>[
      resolve(
        VisitorSummary(
          id: 1,
          name: 'A',
          stateValue: 'submitted',
          visitFrom: future,
          visitTo: future,
        ),
        now: now,
      ),
      resolve(
        VisitorSummary(
          id: 2,
          name: 'A',
          stateValue: 'submitted',
          visitFrom: past,
          visitTo: future,
        ),
        now: now,
        checkIn: past,
      ),
      resolve(
        VisitorSummary(
          id: 3,
          name: 'A',
          stateValue: 'submitted',
          visitTo: past,
        ),
        now: now,
        checkIn: past,
      ),
      resolve(
        VisitorSummary(
          id: 4,
          name: 'A',
          stateValue: 'submitted',
          visitTo: past,
        ),
        now: now,
      ),
      resolve(
        VisitorSummary(
          id: 5,
          name: 'A',
          stateValue: 'submitted',
          visitTo: past,
        ),
        now: now,
        checkIn: past,
        checkOut: past,
      ),
      resolve(
        const VisitorSummary(id: 6, name: 'A', stateValue: 'cancelled'),
        now: now,
      ),
      resolve(
        const VisitorSummary(id: 7, name: 'A', stateValue: 'draft'),
        now: now,
        hasEvidence: false,
      ),
      resolve(
        const VisitorSummary(id: 8, name: 'A', stateValue: 'new'),
        now: now,
        hasEvidence: false,
      ),
    ];

    for (final status in statuses) {
      await pumpStatus(tester, status);
      final label = status.label!;
      final text = tester.widget<Text>(find.text(label));
      expect(
        text.style?.color,
        Colors.white,
        reason: 'status "$label" should use white text',
      );
    }
  });

  testWidgets('hidden statuses render no badge', (tester) async {
    final status = resolve(
      VisitorSummary(
        id: 9,
        name: 'A',
        stateValue: 'submitted',
        visitFrom: past,
        visitTo: future,
      ),
      now: now,
    );

    await pumpStatus(tester, status);

    expect(status.showBadge, isFalse);
    expect(find.text('Submitted'), findsNothing);
    expect(find.byType(Text), findsNothing);
  });
}
