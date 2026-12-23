import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_font_sizes.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_text.dart';
import '../controllers/appearance_controller.dart';

/// The font-size picker on the Appearance screen.
///
/// The slider edits the draft preference like the colour controls do: the
/// sample below follows the draft in real time, while the rest of the app only
/// changes when the resident applies.
class AppFontSizeSection extends StatelessWidget {
  const AppFontSizeSection({required this.controller, super.key});

  final AppearanceController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final value = controller.draft.value.fontSize;
      final device = MediaQuery.textScalerOf(context);
      final style = AppTextStyles.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: 'Font size',
            actionLabel: 'Reset to Default',
            onAction: controller.resetFontSize,
          ),
          4.h.heightBox(),
          Text(
            'Adjust text size across the app. Your phone accessibility '
            'setting still applies.',
            style: TextStyle(
              color: tokens.muted,
              fontSize: 14.sp,
              height: 1.4,
            ),
          ),
          (AppSpacing.fieldGap + 2).heightBox(),
          Container(
            padding: EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: tokens.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Preview',
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${value.toStringAsFixed(0)}sp',
                      key: const Key('font-size-value'),
                      style: TextStyle(
                        color: tokens.brand,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                8.h.heightBox(),
                MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: controller.previewTextScaler(device)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText('Aa · Good Morning', style: style.body),
                      4.h.heightBox(),
                      // Burmese sample so Pyidaungsu is previewed too.
                      AppText('မြန်မာစာ · မင်္ဂလာနံနက်ခင်းပါ', style: style.body),
                    ],
                  ),
                ),
                4.h.heightBox(),
                Slider(
                  key: const Key('font-size-slider'),
                  value: value,
                  min: AppFontSizes.min,
                  max: AppFontSizes.max,
                  divisions: AppFontSizes.divisions,
                  label: '${value.toStringAsFixed(0)}sp',
                  activeColor: tokens.brand,
                  inactiveColor: tokens.surfaceMuted,
                  onChanged: controller.selectFontSize,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${AppFontSizes.min.toInt()}sp',
                      style: TextStyle(color: tokens.faint, fontSize: 14.sp),
                    ),
                    Text(
                      '${AppFontSizes.max.toInt()}sp',
                      style: TextStyle(color: tokens.faint, fontSize: 14.sp),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
