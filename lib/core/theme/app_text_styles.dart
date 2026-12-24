import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app_palette.dart';
import 'app_theme_tokens.dart';

/// The app-wide semantic type scale.
///
/// Every style is built from one base so font family, fallback and size unit
/// cannot drift between screens:
///
/// * display 30 / page title 24 / screen title 26 → w700
/// * section heading 20 / card title 17 → w600
/// * body 15 → w400, body emphasis → w600
/// * secondary 14, caption 13, meta 12 → w400
/// * field labels 14 → w500, input text 16 → w500
/// * buttons 16 → w600
///
/// The static members carry the shipped light palette for the rare call site
/// without a `BuildContext`. Screens should prefer [of], which binds the same
/// scale to the active theme's colours.
abstract final class AppTextStyles {
  static const String _fontFamily = 'DM Sans';
  static const List<String> _fallback = <String>['Pyidaungsu'];

  static TextStyle _style({
    required double size,
    FontWeight weight = FontWeight.w400,
    Color color = AppPalette.ink,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      color: color,
      fontFamily: _fontFamily,
      fontFamilyFallback: _fallback,
      fontSize: size.sp,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Hero number or marketing-size heading.
  static TextStyle get display => _style(
    size: 30,
    weight: FontWeight.w700,
    height: 1.15,
    letterSpacing: -0.4,
  );

  /// Screen level heading, e.g. "Facilities".
  static TextStyle get screenTitle =>
      _style(size: 26, weight: FontWeight.w700, letterSpacing: -0.3);

  /// Title of a pushed page.
  static TextStyle get pageTitle =>
      _style(size: 24, weight: FontWeight.w700, letterSpacing: -0.3);

  /// Group heading inside a screen, e.g. "Your requests".
  static TextStyle get sectionTitle =>
      _style(size: 20, weight: FontWeight.w600, letterSpacing: -0.2);

  /// Card title, e.g. a facility or request name.
  static TextStyle get cardTitle =>
      _style(size: 17, weight: FontWeight.w600, letterSpacing: -0.1);

  /// Default reading size.
  static TextStyle get body =>
      _style(size: 15, weight: FontWeight.w400, height: 1.4);

  /// Reading size with emphasis, for a value that leads a card.
  static TextStyle get bodyStrong =>
      _style(size: 15, weight: FontWeight.w600, height: 1.4);

  /// Supportive prose under a title.
  static TextStyle get secondary => _style(
    size: 14,
    weight: FontWeight.w400,
    color: AppPalette.muted,
    height: 1.4,
  );

  /// Supporting line under a heading or field.
  static TextStyle get caption => _style(
    size: 13,
    weight: FontWeight.w400,
    color: AppPalette.muted,
    height: 1.35,
  );

  /// Smallest text still used, for reference ids and timestamps.
  static TextStyle get meta => _style(
    size: 12,
    weight: FontWeight.w400,
    color: AppPalette.faint,
    height: 1.3,
  );

  /// Small label, e.g. a form field or navigation caption.
  static TextStyle get label => _style(size: 14, weight: FontWeight.w500);

  /// Field label above an input.
  static TextStyle get fieldLabel => label;

  /// Text inside an input.
  static TextStyle get fieldValue => _style(size: 16, weight: FontWeight.w500);

  /// Primary and secondary button labels.
  static TextStyle get button => _style(size: 16, weight: FontWeight.w600);

  /// Bottom navigation captions.
  static TextStyle get navigation =>
      _style(size: 13, weight: FontWeight.w500, height: 1.1);

  /// A link or other interactive label, in the brand colour.
  static TextStyle get link =>
      _style(size: 15, weight: FontWeight.w600, color: AppPalette.brand);

  /// The same type scale, bound to the colours of the active theme.
  static Bound of(BuildContext context) => Bound(AppThemeTokens.of(context));
}

/// [AppTextStyles] resolved against a theme: same sizes and weights, colours
/// from [AppThemeTokens].
class Bound {
  Bound(this.tokens);

  final AppThemeTokens tokens;

  TextStyle get display => AppTextStyles.display.copyWith(color: tokens.ink);
  TextStyle get screenTitle =>
      AppTextStyles.screenTitle.copyWith(color: tokens.ink);
  TextStyle get pageTitle =>
      AppTextStyles.pageTitle.copyWith(color: tokens.ink);
  TextStyle get sectionTitle =>
      AppTextStyles.sectionTitle.copyWith(color: tokens.ink);
  TextStyle get cardTitle =>
      AppTextStyles.cardTitle.copyWith(color: tokens.ink);
  TextStyle get body => AppTextStyles.body.copyWith(color: tokens.ink);
  TextStyle get bodyStrong =>
      AppTextStyles.bodyStrong.copyWith(color: tokens.ink);
  TextStyle get secondary =>
      AppTextStyles.secondary.copyWith(color: tokens.muted);
  TextStyle get caption => AppTextStyles.caption.copyWith(color: tokens.muted);
  TextStyle get meta => AppTextStyles.meta.copyWith(color: tokens.faint);
  TextStyle get label => AppTextStyles.label.copyWith(color: tokens.ink);
  TextStyle get fieldLabel => label;
  TextStyle get fieldValue =>
      AppTextStyles.fieldValue.copyWith(color: tokens.ink);
  TextStyle get button => AppTextStyles.button;
  TextStyle get navigation => AppTextStyles.navigation;
  TextStyle get link => AppTextStyles.link.copyWith(color: tokens.brand);
}
