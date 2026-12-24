import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/widgets/app_detail_app_bar.dart';
import 'package:test/core/widgets/app_font_size_scope.dart';

const String _shortSubtitle = 'Requests for your unit';
const String _longSubtitle =
    'Choose your arrival date, time and expected departure for this visitor '
    'parking request before continuing';
const String _longMyanmarSubtitle =
    'သင့်ရောက်ရာရက်နှင့် အချိန်ကို ရွေးချယ်ပြီး ဆက်လက်မလုပ်ဆောင်မီ '
    'ဤဧည့်သည်ကားရပ်နားမှုတောင်းဆိုမှုအတွက် မျှော်မှန်းထွက်ခွာချိန်ကို သတ်မှတ်ပါ';
const String _longChineseSubtitle = '继续之前，请选择此次访客停车的到达日期、时间和预计离开时间';

Future<void> pumpDetailAppBar(
  WidgetTester tester, {
  required String subtitle,
  double fontSize = 15,
  double deviceScale = 1.0,
  List<Widget> actions = const [],
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(Get.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => GetMaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844))
              .copyWith(textScaler: TextScaler.linear(deviceScale)),
          child: AppFontSizeScope(
            fontSize: fontSize,
            child: Scaffold(
              appBar: AppDetailAppBar(
                title: 'Guest vehicle parking',
                subtitle: subtitle,
                actions: actions,
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

double barHeight(WidgetTester tester) =>
    tester.getSize(find.byType(AppDetailAppBar)).height;

void main() {
  for (final fontSize in <double>[12, 15, 18, 20, 24]) {
    for (final deviceScale in <double>[1.0, 2.0]) {
      testWidgets(
        'long subtitle does not overflow at ${fontSize}sp with device scale '
        '$deviceScale',
        (tester) async {
          await pumpDetailAppBar(
            tester,
            subtitle: _longSubtitle,
            fontSize: fontSize,
            deviceScale: deviceScale,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final entry in <String, String>{
    'Myanmar': _longMyanmarSubtitle,
    'Chinese': _longChineseSubtitle,
  }.entries) {
    testWidgets(
      'long ${entry.key} subtitle does not overflow at the maximum size',
      (tester) async {
        await pumpDetailAppBar(
          tester,
          subtitle: entry.value,
          fontSize: 24,
          deviceScale: 2.0,
        );

        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the subtitle wraps instead of being truncated to one line', (
    tester,
  ) async {
    await pumpDetailAppBar(
      tester,
      subtitle: _longSubtitle,
      fontSize: 20,
      deviceScale: 2.0,
    );

    final subtitle = tester.widget<Text>(find.text(_longSubtitle));
    expect(subtitle.maxLines, 2);
    expect(subtitle.overflow, TextOverflow.ellipsis);
  });

  testWidgets('the bar grows with wrapped subtitles', (tester) async {
    await pumpDetailAppBar(tester, subtitle: _shortSubtitle);
    final short = barHeight(tester);

    await pumpDetailAppBar(
      tester,
      subtitle: _longSubtitle,
      fontSize: 20,
      deviceScale: 2.0,
    );
    final long = barHeight(tester);

    expect(long, greaterThan(short));
  });

  testWidgets('a short subtitle keeps the original 42px content row', (
    tester,
  ) async {
    await pumpDetailAppBar(tester, subtitle: _shortSubtitle);

    // pageTop 18 + content 42 + bottom padding 14 + the 1px hairline.
    expect(barHeight(tester), 75);
  });

  testWidgets('trailing actions do not overflow the bar', (tester) async {
    await pumpDetailAppBar(
      tester,
      subtitle: _shortSubtitle,
      actions: [
        IconButton(onPressed: () {}, icon: const Icon(Icons.refresh_rounded)),
      ],
    );

    expect(tester.takeException(), isNull);
    // The action never pushes the row past the reserved app bar cap.
    expect(barHeight(tester), lessThanOrEqualTo(200));
  });

  testWidgets('a very narrow screen does not overflow', (tester) async {
    tester.view.physicalSize = const Size(280, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(Get.reset);

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, _) => GetMaterialApp(
          theme: AppTheme.light,
          home: AppFontSizeScope(
            fontSize: 20,
            child: Scaffold(
              appBar: const AppDetailAppBar(
                title: 'Parking request',
                subtitle: _longSubtitle,
              ),
              body: const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
