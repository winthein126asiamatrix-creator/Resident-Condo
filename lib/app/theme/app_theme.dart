import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_font_sizes.dart';
import '../../core/theme/app_theme_tokens.dart';

/// Builds the app's [ThemeData] from a brand seed colour.
///
/// Material 3's `ColorScheme.fromSeed` derives the tonal palette, and
/// [AppThemeTokens] carries the neutral surfaces alongside it. Keeping both in
/// one place is what lets the Appearance screen offer a colour and have the
/// whole app follow.
abstract final class AppTheme {
  /// The colour the app shipped with, used by "Reset to Default".
  static const defaultSeed = AppPalette.brand;

  static ThemeData get light => forSeed(defaultSeed, Brightness.light);

  static ThemeData get dark => forSeed(defaultSeed, Brightness.dark);

  /// The Material 3 scheme for a seed, exposed so screens that preview a colour
  /// (the Appearance screen) paint with exactly what the app will use.
  ///
  /// `ColorScheme.fromSeed` is used for the tonal palette, then the primary is
  /// overridden with the seed itself in light mode. Without that override a
  /// resident who taps Indigo would get a slightly different indigo on the
  /// Material controls (radio, checkbox, switch, cursor) than on the buttons,
  /// because those read `colorScheme.primary` while the buttons read the
  /// token. Overriding keeps one brand colour across both.
  ///
  /// Dark mode keeps the generated primary: the raw seed would be too dark to
  /// read against a dark canvas.
  static ColorScheme schemeFor(Color seed, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    if (brightness == Brightness.dark) {
      return scheme.copyWith(
        surface: AppPalette.darkSurface,
        surfaceContainerHighest: AppPalette.darkBorder,
        onSurface: AppPalette.darkText,
        onSurfaceVariant: AppPalette.darkTextSecondary,
        outline: AppPalette.darkBorder,
      );
    }
    if (brightness == Brightness.light) {
      return scheme.copyWith(
        primary: seed,
        onPrimary: AppThemeTokens.onColor(seed),
      );
    }
    return scheme;
  }

  static ThemeData forSeed(Color seed, Brightness brightness) {
    final colorScheme = schemeFor(seed, brightness);
    final tokens = AppThemeTokens.from(colorScheme, seed);
    final dark = brightness == Brightness.dark;

    final theme = ThemeData(
      useMaterial3: true,
      fontFamily: 'DM Sans',
      fontFamilyFallback: const ['Pyidaungsu'],
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.canvas,
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: _textTheme(tokens),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: tokens.brandSoft,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.brand : tokens.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? tokens.brand : tokens.muted,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        space: 1,
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.brand,
        linearTrackColor: tokens.surfaceMuted,
        circularTrackColor: tokens.surfaceMuted,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? Color(0xFF23302E) : Color(0xFF1D2B2A),
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: tokens.brand,
        inactiveTrackColor: tokens.surfaceMuted,
        thumbColor: tokens.brand,
        overlayColor: tokens.brand.withValues(alpha: 0.12),
        trackHeight: 6,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.brand,
          foregroundColor: tokens.onBrand,
          minimumSize: Size(0, 48),
          textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
    // Material's own defaults go down to 11sp (labelSmall); the resident's
    // minimum applies to every style the framework and the app render.
    return theme.copyWith(textTheme: _withMinimumTextSize(theme.textTheme));
  }

  /// The Material text hierarchy, aligned with the app's semantic scale.
  ///
  /// Raw sizes (not `.sp`) so building a theme never depends on ScreenUtil
  /// having been initialised; the Appearance text scaler still applies at
  /// render time through `MediaQuery`.
  static TextTheme _textTheme(AppThemeTokens tokens) {
    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      double? height,
    }) {
      return TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );
    }

    return TextTheme(
      displayLarge: style(30, FontWeight.w700, tokens.ink, height: 1.15),
      displayMedium: style(28, FontWeight.w700, tokens.ink, height: 1.15),
      displaySmall: style(26, FontWeight.w700, tokens.ink, height: 1.2),
      headlineLarge: style(24, FontWeight.w700, tokens.ink, height: 1.2),
      headlineMedium: style(22, FontWeight.w700, tokens.ink, height: 1.2),
      headlineSmall: style(20, FontWeight.w600, tokens.ink, height: 1.25),
      titleLarge: style(18, FontWeight.w600, tokens.ink, height: 1.25),
      titleMedium: style(16, FontWeight.w600, tokens.ink, height: 1.3),
      titleSmall: style(15, FontWeight.w600, tokens.ink, height: 1.3),
      bodyLarge: style(16, FontWeight.w400, tokens.ink, height: 1.4),
      bodyMedium: style(14, FontWeight.w400, tokens.ink, height: 1.4),
      bodySmall: style(13, FontWeight.w400, tokens.muted, height: 1.35),
      labelLarge: style(15, FontWeight.w600, tokens.ink),
      labelMedium: style(14, FontWeight.w500, tokens.ink),
      labelSmall: style(12, FontWeight.w500, tokens.muted),
    );
  }

  static TextTheme _withMinimumTextSize(TextTheme base) {
    TextStyle? clamp(TextStyle? style) {
      final size = style?.fontSize;
      if (style == null || size == null || size >= AppFontSizes.min) {
        return style;
      }
      return style.copyWith(fontSize: AppFontSizes.min);
    }

    return TextTheme(
      displayLarge: clamp(base.displayLarge),
      displayMedium: clamp(base.displayMedium),
      displaySmall: clamp(base.displaySmall),
      headlineLarge: clamp(base.headlineLarge),
      headlineMedium: clamp(base.headlineMedium),
      headlineSmall: clamp(base.headlineSmall),
      titleLarge: clamp(base.titleLarge),
      titleMedium: clamp(base.titleMedium),
      titleSmall: clamp(base.titleSmall),
      bodyLarge: clamp(base.bodyLarge),
      bodyMedium: clamp(base.bodyMedium),
      bodySmall: clamp(base.bodySmall),
      labelLarge: clamp(base.labelLarge),
      labelMedium: clamp(base.labelMedium),
      labelSmall: clamp(base.labelSmall),
    );
  }
}
