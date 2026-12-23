import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/theme/app_font_sizes.dart';

void main() {
  test('clamps to the 12-24 range', () {
    expect(AppFontSizes.clamp(8), 12);
    expect(AppFontSizes.clamp(12), 12);
    expect(AppFontSizes.clamp(16), 16);
    expect(AppFontSizes.clamp(20), 20);
    expect(AppFontSizes.clamp(24), 24);
    expect(AppFontSizes.clamp(30), 24);
  });

  test('the default is 16sp and scales by exactly 1.0', () {
    expect(AppFontSizes.defaultValue, 16);
    expect(AppFontSizes.factorFor(16), 1.0);
  });

  test('factors follow the 1sp steps from the 16sp baseline', () {
    expect(AppFontSizes.factorFor(12), closeTo(0.75, 1e-9));
    expect(AppFontSizes.factorFor(18), closeTo(1.125, 1e-9));
    expect(AppFontSizes.factorFor(20), closeTo(1.25, 1e-9));
    expect(AppFontSizes.factorFor(24), closeTo(1.5, 1e-9));
  });

  test('the slider has one division per 1sp step', () {
    expect(AppFontSizes.divisions, 12);
  });
}
