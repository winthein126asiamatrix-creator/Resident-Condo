import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/theme/app_theme_tokens.dart';
import 'package:test/core/widgets/app_status_pill.dart';

Future<void> pumpPill(WidgetTester tester, Widget pill) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        home: Scaffold(body: Center(child: pill)),
      ),
    ),
  );
}

void main() {
  testWidgets('the shared default text colour is unchanged', (tester) async {
    await pumpPill(tester, const AppStatusPill(label: 'Default'));

    final text = tester.widget<Text>(find.text('Default'));
    expect(text.style?.color, AppThemeTokens.fallback().brand);
    expect(text.style?.color, isNot(Colors.white));
  });

  testWidgets('an explicit white text colour is honoured', (tester) async {
    await pumpPill(
      tester,
      const AppStatusPill(label: 'White', textColor: Colors.white),
    );

    final text = tester.widget<Text>(find.text('White'));
    expect(text.style?.color, Colors.white);
  });
}
