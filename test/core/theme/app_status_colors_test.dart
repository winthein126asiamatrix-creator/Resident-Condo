import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/theme/app_palette.dart';
import 'package:test/core/theme/app_status_colors.dart';
import 'package:test/core/theme/app_theme_tokens.dart';
import 'package:test/core/widgets/app_status_pill.dart';

double _contrast(Color a, Color b) {
  double luminance(Color color) {
    final channels = <double>[
      color.red / 255,
      color.green / 255,
      color.blue / 255,
    ].map(
      (c) => c <= 0.03928
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4).toDouble(),
    );
    return 0.2126 * channels.elementAt(0) +
        0.7152 * channels.elementAt(1) +
        0.0722 * channels.elementAt(2);
  }

  final l1 = luminance(a);
  final l2 = luminance(b);
  return (l1 > l2 ? l1 + 0.05 : l2 + 0.05) /
      (l1 < l2 ? l1 + 0.05 : l2 + 0.05);
}

Widget _themed(Widget child, {required ThemeData theme}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (context, _) => MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  test('required semantic statuses use the expected colour families', () {
    final amber = AppStatusTone.pending.fill;
    final green = AppStatusTone.approved.fill;
    final red = AppStatusTone.rejected.fill;
    final grey = AppStatusTone.cancelled.fill;
    final blue = AppStatusTone.completed.fill;
    final purple = AppStatusTone.assigned.fill;

    expect(AppStatusTone.pending.fill, amber);
    expect(AppStatusTone.unpaid.fill, amber);
    expect(AppStatusTone.approved.fill, green);
    expect(AppStatusTone.confirmed.fill, green);
    expect(AppStatusTone.paid.fill, green);
    expect(AppStatusTone.rejected.fill, red);
    expect(AppStatusTone.overdue.fill, red);
    expect(AppStatusTone.cancelled.fill, grey);
    expect(AppStatusTone.expired.fill, grey);
    expect(AppStatusTone.completed.fill, blue);
    expect(AppStatusTone.inProgress.fill, blue);
    expect(AppStatusTone.assigned.fill, purple);

    expect(amber, AppPalette.warning);
    expect(green, AppPalette.success);
    expect(red, AppPalette.danger);
    expect(grey, AppPalette.mutedStrong);
    expect(blue, isNot(AppPalette.success));
    expect(blue, isNot(AppPalette.brand));
    expect(purple, AppPalette.info);
  });

  test('every solid status fill meets WCAG AA with white text', () {
    for (final tone in AppStatusTone.values) {
      expect(
        _contrast(Colors.white, tone.fill),
        greaterThanOrEqualTo(4.5),
        reason: '${tone.name} needs AA contrast with white text',
      );
    }
  });

  testWidgets('tinted status labels stay legible in light and dark themes', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(_themed(const SizedBox.shrink(), theme: theme));
      final context = tester.element(find.byType(SizedBox));
      final surface = AppThemeTokens.of(context).surface;

      for (final tone in AppStatusTone.values) {
        expect(
          _contrast(tone.labelOf(context), surface),
          greaterThanOrEqualTo(4.5),
          reason:
              '${tone.name} label on ${theme.colorScheme.brightness} surface',
        );
      }
    }
  });

  testWidgets('a status pill icon is visible on its solid fill', (tester) async {
    await tester.pumpWidget(
      _themed(
        const AppStatusPill(
          label: 'Approved',
          color: AppStatusColors.green,
          textColor: Colors.white,
          icon: Icons.check_circle_rounded,
        ),
        theme: AppTheme.light,
      ),
    );

    final text = tester.widget<Text>(find.text('Approved'));
    final icon = tester.widget<Icon>(find.byIcon(Icons.check_circle_rounded));
    expect(text.style?.color, Colors.white);
    expect(icon.color, Colors.white);
  });
}
