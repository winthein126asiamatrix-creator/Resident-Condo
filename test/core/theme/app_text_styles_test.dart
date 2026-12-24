import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/theme/app_font_sizes.dart';
import 'package:test/core/theme/app_text_styles.dart';

/// Reads the semantic scale inside a real app theme, so `.sp` has a design
/// size and `AppThemeTokens` is available.
Future<Map<String, TextStyle>> _readScale(WidgetTester tester) async {
  late Map<String, TextStyle> styles;
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            final text = AppTextStyles.of(context);
            styles = <String, TextStyle>{
              'display': text.display,
              'screenTitle': text.screenTitle,
              'pageTitle': text.pageTitle,
              'sectionTitle': text.sectionTitle,
              'cardTitle': text.cardTitle,
              'body': text.body,
              'bodyStrong': text.bodyStrong,
              'secondary': text.secondary,
              'caption': text.caption,
              'meta': text.meta,
              'label': text.label,
              'fieldLabel': text.fieldLabel,
              'fieldValue': text.fieldValue,
              'button': text.button,
              'navigation': text.navigation,
              'link': text.link,
            };
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return styles;
}

void main() {
  test('the Material text theme keeps the app font stack', () {
    final body = AppTheme.light.textTheme.bodyMedium!;

    expect(body.fontFamily, 'DM Sans');
    expect(body.fontFamilyFallback, contains('Pyidaungsu'));
  });

  testWidgets('the semantic scale is ordered from display to meta', (
    tester,
  ) async {
    final styles = await _readScale(tester);
    double size(String name) => styles[name]!.fontSize!;

    expect(size('display'), greaterThan(size('pageTitle')));
    expect(size('screenTitle'), greaterThan(size('sectionTitle')));
    expect(size('pageTitle'), greaterThan(size('sectionTitle')));
    expect(size('sectionTitle'), greaterThan(size('cardTitle')));
    expect(size('cardTitle'), greaterThan(size('body')));
    expect(size('body'), greaterThan(size('secondary')));
    expect(size('secondary'), greaterThan(size('caption')));
    expect(size('caption'), greaterThan(size('meta')));
    expect(size('fieldValue'), greaterThan(size('fieldLabel')));
  });

  testWidgets('no style drops below the readable minimum', (tester) async {
    final styles = await _readScale(tester);

    for (final entry in styles.entries) {
      expect(
        entry.value.fontSize,
        greaterThanOrEqualTo(AppFontSizes.min),
        reason: '${entry.key} must stay readable',
      );
    }
  });

  testWidgets('only the shipped DM Sans weights are used', (tester) async {
    final styles = await _readScale(tester);
    const shipped = <int>{400, 500, 600, 700};

    for (final entry in styles.entries) {
      final weight = entry.value.fontWeight?.value ?? 400;
      expect(
        shipped,
        contains(weight),
        reason: '${entry.key} uses a synthetic weight ($weight)',
      );
    }
  });

  testWidgets('every style keeps the DM Sans / Pyidaungsu font setup', (
    tester,
  ) async {
    final styles = await _readScale(tester);

    for (final entry in styles.entries) {
      expect(entry.value.fontFamily, 'DM Sans', reason: entry.key);
      expect(
        entry.value.fontFamilyFallback,
        contains('Pyidaungsu'),
        reason: entry.key,
      );
    }
  });
}
