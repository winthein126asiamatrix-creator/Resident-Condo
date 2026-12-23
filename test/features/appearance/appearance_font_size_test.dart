import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:test/core/theme/app_font_sizes.dart';
import 'package:test/core/theme/app_text_scaler.dart';
import 'package:test/features/appearance/data/datasources/appearance_local_data_source.dart';
import 'package:test/features/appearance/data/repositories/appearance_repository_impl.dart';
import 'package:test/features/appearance/domain/usecases/appearance_usecases.dart';
import 'package:test/features/appearance/presentation/controllers/appearance_controller.dart';
import 'package:test/features/appearance/presentation/pages/appearance_page.dart';
import 'package:test/core/widgets/app_primary_action.dart';

Future<AppearanceController> pumpAppearancePage(
  WidgetTester tester, {
  double fontSize = AppFontSizes.defaultValue,
  Size viewSize = const Size(390, 2400),
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'appearance.active_account_id': '1',
    'appearance.1.seed_color': 0xFF0F766E,
    'appearance.1.brightness_mode': 'system',
    'appearance.1.font_size': fontSize,
  });
  final preferences = await SharedPreferences.getInstance();

  tester.view.physicalSize = viewSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  final controller = AppearanceController(
    AppearanceUseCases(
      AppearanceRepositoryImpl(AppearanceLocalDataSource(preferences)),
    ),
  );
  Get.put<AppearanceController>(controller);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 2400),
      builder: (context, _) => GetMaterialApp(home: const AppearancePage()),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('the slider starts at the default and shows its value', (
    tester,
  ) async {
    await pumpAppearancePage(tester);

    final slider = tester.widget<Slider>(
      find.byKey(const Key('font-size-slider')),
    );
    expect(slider.value, AppFontSizes.defaultValue);
    expect(slider.min, AppFontSizes.min);
    expect(slider.max, AppFontSizes.max);
    expect(slider.divisions, AppFontSizes.divisions);
    expect(find.text('16sp'), findsOneWidget);
  });

  testWidgets('moving the slider updates the value and the preview', (
    tester,
  ) async {
    final controller = await pumpAppearancePage(tester);

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      18,
    );
    await tester.pumpAndSettle();

    expect(controller.draft.value.fontSize, 18);
    expect(find.text('18sp'), findsOneWidget);

    final previewElement = tester.element(find.text('Aa · Good Morning'));
    final scaler = MediaQuery.textScalerOf(previewElement);
    expect(scaler, isA<AppTextScaler>());
    expect((scaler as AppTextScaler).fontSize, 18);
  });

  testWidgets('reset puts the draft size back to the default', (tester) async {
    final controller = await pumpAppearancePage(tester, fontSize: 19);

    expect(find.text('19sp'), findsOneWidget);

    await tester.tap(find.text('Reset to Default').last);
    await tester.pumpAndSettle();

    expect(controller.draft.value.fontSize, AppFontSizes.defaultValue);
    expect(find.text('16sp'), findsOneWidget);
  });

  testWidgets('applying persists the size and updates the applied value', (
    tester,
  ) async {
    final controller = await pumpAppearancePage(tester);

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      17,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('appearance-apply')));
    await tester.pumpAndSettle();

    expect(controller.saved.value.fontSize, 17);
    expect(controller.appliedFontSize, 17);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('appearance.1.font_size'), 17);
  });

  testWidgets('the slider reaches 24 and applies it', (tester) async {
    final controller = await pumpAppearancePage(tester);

    final slider = tester.widget<Slider>(
      find.byKey(const Key('font-size-slider')),
    );
    expect(slider.max, 24);
    slider.onChanged!(24);
    await tester.pumpAndSettle();

    final valueText = tester.widget<Text>(
      find.byKey(const Key('font-size-value')),
    );
    expect(valueText.data, '24sp');

    await tester.tap(find.byKey(const Key('appearance-apply')));
    await tester.pumpAndSettle();

    expect(controller.appliedFontSize, 24);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('appearance.1.font_size'), 24);
  });

  testWidgets('the apply label names the pending change', (tester) async {
    await pumpAppearancePage(tester);

    AppPrimaryAction button() => tester.widget<AppPrimaryAction>(
      find.byKey(const Key('appearance-apply')),
    );

    expect(button().label, 'Apply Theme');
    expect(button().onPressed, isNull);

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      18,
    );
    await tester.pumpAndSettle();
    expect(button().label, 'Apply Font Size');
    expect(button().onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('appearance-seed-blue')));
    await tester.pumpAndSettle();
    expect(button().label, 'Apply Changes');

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      AppFontSizes.defaultValue,
    );
    await tester.pumpAndSettle();
    expect(button().label, 'Apply Theme');
  });

  testWidgets('applying a font change leaves the theme alone', (tester) async {
    final controller = await pumpAppearancePage(tester);
    final initialColor = controller.saved.value.seedColor;

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      24,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appearance-apply')));
    await tester.pumpAndSettle();

    expect(controller.saved.value.fontSize, 24);
    expect(controller.saved.value.seedColor, initialColor);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('appearance.1.font_size'), 24);
    expect(
      preferences.getInt('appearance.1.seed_color'),
      initialColor.toARGB32(),
    );
  });

  testWidgets('applying a theme change leaves the font size alone', (
    tester,
  ) async {
    final controller = await pumpAppearancePage(tester, fontSize: 18);

    await tester.tap(find.byKey(const Key('appearance-seed-blue')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('appearance-apply')));
    await tester.pumpAndSettle();

    expect(controller.saved.value.fontSize, 18);
    expect(controller.saved.value.seedColor, const Color(0xFF2563EB));

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getDouble('appearance.1.font_size'), 18);
    expect(preferences.getInt('appearance.1.seed_color'), 0xFF2563EB);
  });

  testWidgets('reopening starts from the applied value with nothing pending', (
    tester,
  ) async {
    final controller = await pumpAppearancePage(tester);

    tester.widget<Slider>(find.byKey(const Key('font-size-slider'))).onChanged!(
      24,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appearance-apply')));
    await tester.pumpAndSettle();

    // Leaving discards the preview; reopening seeds it from the applied value.
    controller.discardPreview();
    controller.startPreview();

    expect(controller.draft.value, controller.saved.value);
    expect(controller.hasUnsavedChanges, isFalse);
    final valueText = tester.widget<Text>(
      find.byKey(const Key('font-size-value')),
    );
    expect(valueText.data, '24sp');
  });

  testWidgets('the saved size is restored on startup', (tester) async {
    final controller = await pumpAppearancePage(tester, fontSize: 20);

    expect(controller.appliedFontSize, 20);
    final valueText = tester.widget<Text>(
      find.byKey(const Key('font-size-value')),
    );
    expect(valueText.data, '20sp');
  });

  testWidgets('the appearance page lays out at the maximum size', (
    tester,
  ) async {
    await pumpAppearancePage(tester, fontSize: AppFontSizes.max);

    expect(tester.takeException(), isNull);
  });

  testWidgets('the appearance page lays out at the maximum size on a small '
      'screen', (tester) async {
    await pumpAppearancePage(
      tester,
      fontSize: AppFontSizes.max,
      viewSize: const Size(320, 2400),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('the appearance page lays out at the minimum size', (
    tester,
  ) async {
    await pumpAppearancePage(tester, fontSize: 12);

    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved size is preserved instead of being migrated', (
    tester,
  ) async {
    // 15sp was the old default: an explicit saved value must not be
    // overwritten with the new 16sp default.
    final controller = await pumpAppearancePage(tester, fontSize: 15);

    expect(controller.appliedFontSize, 15);
    final valueText = tester.widget<Text>(
      find.byKey(const Key('font-size-value')),
    );
    expect(valueText.data, '15sp');
  });
}
