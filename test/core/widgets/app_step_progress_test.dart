import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/widgets/app_step_progress.dart';

const _steps = <AppProgressStep>[
  AppProgressStep(title: 'Requested'),
  AppProgressStep(title: 'Assigned'),
  AppProgressStep(title: 'In Progress'),
  AppProgressStep(title: 'Completed'),
];

Future<void> _pumpTimeline(
  WidgetTester tester, {
  required int currentIndex,
  List<AppProgressStep> steps = _steps,
  String? title = 'Request progress',
  AppProgressTerminal? terminal,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: Size(width, 844),
      builder: (context, _) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AppProgressTimeline(
              steps: steps,
              currentIndex: currentIndex,
              title: title,
              terminal: terminal,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders completed, current and upcoming steps differently', (
    tester,
  ) async {
    await _pumpTimeline(tester, currentIndex: 1);

    expect(find.text('Request progress'), findsOneWidget);
    // Step 0 is done: a tick.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    // Steps 2-4 are numbered; the current one keeps its number too.
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    for (var index = 0; index < _steps.length; index++) {
      expect(find.byKey(Key('progress-step-$index')), findsOneWidget);
    }
  });

  testWidgets('a value past the last step finishes every step', (tester) async {
    await _pumpTimeline(tester, currentIndex: _steps.length);

    expect(find.byIcon(Icons.check_rounded), findsNWidgets(_steps.length));
    expect(find.text('1'), findsNothing);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('-1 leaves every step upcoming', (tester) async {
    await _pumpTimeline(tester, currentIndex: -1);

    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('renders a terminal notice with its timestamp', (tester) async {
    await _pumpTimeline(
      tester,
      currentIndex: -1,
      terminal: const AppProgressTerminal(
        label: 'Cancelled',
        subtitle: 'Dec 1, 2026',
      ),
    );

    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Dec 1, 2026'), findsOneWidget);
    expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
  });

  testWidgets('omits the terminal notice when none is given', (tester) async {
    await _pumpTimeline(tester, currentIndex: 2);

    expect(find.byIcon(Icons.cancel_rounded), findsNothing);
  });

  testWidgets('omits subtitles that are null', (tester) async {
    await _pumpTimeline(tester, currentIndex: 2);

    expect(find.text(''), findsNothing);
  });

  testWidgets('spells out step state for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();

    await _pumpTimeline(tester, currentIndex: 1);

    // The row merges its circle label with the step text, so match the state
    // words as patterns rather than requiring an exact node label.
    expect(find.bySemanticsLabel(RegExp('Done, completed')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('current step')), findsOneWidget);
    // Adjacent upcoming rows may merge into one semantics node, so each
    // step's label is matched independently rather than counted.
    expect(find.bySemanticsLabel(RegExp('Step 3, not started')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Step 4, not started')), findsOneWidget);

    handle.dispose();
  });

  testWidgets('long labels and timestamps do not overflow a narrow phone', (
    tester,
  ) async {
    await _pumpTimeline(
      tester,
      width: 320,
      currentIndex: 2,
      steps: const <AppProgressStep>[
        AppProgressStep(
          title: 'Requested with a very long status label',
          subtitle: 'Nov 25, 2026 · 2:39 PM',
        ),
        AppProgressStep(
          title: 'Assigned to the maintenance technician',
          subtitle: 'Nov 26, 2026 · 10:05 AM',
        ),
        AppProgressStep(title: 'In Progress'),
        AppProgressStep(title: 'Completed'),
      ],
      terminal: const AppProgressTerminal(
        label: 'Cancelled',
        subtitle: 'Nov 27, 2026 · 8:12 AM',
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('the horizontal step row still renders', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, _) => const MaterialApp(
          home: Scaffold(body: AppStepProgress(steps: _steps, currentIndex: 1)),
        ),
      ),
    );

    expect(find.byType(AppStepProgress), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('Assigned'), findsOneWidget);
  });
}
