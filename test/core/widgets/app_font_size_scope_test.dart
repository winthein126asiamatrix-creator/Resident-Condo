import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/widgets/app_font_size_scope.dart';

Future<TextScaler> pumpScope(
  WidgetTester tester, {
  required double fontSize,
  TextScaler device = const TextScaler.linear(1.0),
}) async {
  late TextScaler scaler;
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData().copyWith(textScaler: device),
        child: AppFontSizeScope(
          fontSize: fontSize,
          child: Builder(
            builder: (context) {
              scaler = MediaQuery.textScalerOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    ),
  );
  return scaler;
}

void main() {
  testWidgets('the default size leaves the device scaler untouched', (
    tester,
  ) async {
    const device = TextScaler.linear(1.3);
    final scaler = await pumpScope(tester, fontSize: 16, device: device);

    expect(scaler, device);
  });

  testWidgets('the resident factor multiplies the device scaler', (
    tester,
  ) async {
    final scaler = await pumpScope(
      tester,
      fontSize: 20,
      device: const TextScaler.linear(1.3),
    );

    expect(scaler.scale(10), closeTo(10 * 1.3 * (20 / 16), 1e-9));
  });

  testWidgets('never renders text below 12sp at the minimum', (tester) async {
    final scaler = await pumpScope(tester, fontSize: 12);

    expect(scaler.scale(10), 12);
    expect(scaler.scale(8), 12);
    expect(scaler.scale(15), 12); // 15 × 0.75 = 11.25, floored to 12
    expect(scaler.scale(26), closeTo(19.5, 1e-9)); // 26 × 0.75
  });

  testWidgets('device accessibility scaling still applies at the minimum', (
    tester,
  ) async {
    final scaler = await pumpScope(
      tester,
      fontSize: 12,
      device: const TextScaler.linear(1.5),
    );

    expect(scaler.scale(10), closeTo(12, 1e-9)); // 10 × 1.5 × 0.75, floored
    expect(scaler.scale(20), closeTo(22.5, 1e-9)); // 20 × 1.5 × 0.75
  });
}
