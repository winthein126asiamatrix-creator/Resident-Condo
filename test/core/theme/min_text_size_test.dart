import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/theme/app_font_sizes.dart';

void main() {
  test('no Material text style is below the 12sp minimum', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final textTheme = theme.textTheme;
      final styles = <String, TextStyle?>{
        'displayLarge': textTheme.displayLarge,
        'displayMedium': textTheme.displayMedium,
        'displaySmall': textTheme.displaySmall,
        'headlineLarge': textTheme.headlineLarge,
        'headlineMedium': textTheme.headlineMedium,
        'headlineSmall': textTheme.headlineSmall,
        'titleLarge': textTheme.titleLarge,
        'titleMedium': textTheme.titleMedium,
        'titleSmall': textTheme.titleSmall,
        'bodyLarge': textTheme.bodyLarge,
        'bodyMedium': textTheme.bodyMedium,
        'bodySmall': textTheme.bodySmall,
        'labelLarge': textTheme.labelLarge,
        'labelMedium': textTheme.labelMedium,
        'labelSmall': textTheme.labelSmall,
      };
      for (final entry in styles.entries) {
        final size = entry.value?.fontSize;
        if (size == null) continue;
        expect(
          size,
          greaterThanOrEqualTo(AppFontSizes.min),
          reason: '${theme.brightness.name} ${entry.key}',
        );
      }
    }
  });
}
