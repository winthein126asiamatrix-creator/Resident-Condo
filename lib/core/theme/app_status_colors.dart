import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_theme_tokens.dart';

/// Semantic colour roles shared by every resident-facing status badge.
///
/// The fills are deliberately fixed rather than derived from the resident's
/// chosen brand seed: a Pending invoice and a Pending reservation must keep the
/// same meaning and the same colour under every theme. All [fill] values are
/// dark enough for [Colors.white] text (WCAG AA >= 4.5:1) in both light and
/// dark modes.
///
/// Tones that do not map cleanly onto the shared lifecycle vocabulary
/// (Upcoming, Checked in, Reserved, ...) have their own role here so they keep
/// a distinct meaning instead of silently borrowing an unrelated status colour.
enum AppStatusTone {
  /// Awaiting a decision: amber.
  pending,

  /// Request accepted: green.
  approved,

  /// Booking/order confirmed: green.
  confirmed,

  /// Invoice or fee not yet settled: amber.
  unpaid,

  /// Invoice or fee settled: green.
  paid,

  /// Request denied or action failed: red.
  rejected,

  /// Past due: red.
  overdue,

  /// Payment attempt failed: red.
  failed,

  /// Withdrawn, closed or called off: neutral grey.
  cancelled,

  /// Term ended without being renewed: neutral grey.
  expired,

  /// Terminal/inactive without a negative judgement: neutral grey.
  neutral,

  /// Finished work: blue.
  completed,

  /// Work underway: blue.
  inProgress,

  /// Work or resource assigned to someone: purple.
  assigned,

  /// Future scheduled event (visitor, reservation): cyan, distinct from assigned.
  scheduled,

  /// Currently present or in use: green.
  active,

  /// Finished visit/stay: neutral grey.
  checkedOut,

  /// Review or appeal awaiting attention: amber.
  underReview,

  /// Term approaching its end: amber.
  expiringSoon,

  /// Billed but not yet settled: amber.
  invoiced,

  /// Storage or parking spot available: green.
  available,

  /// Storage or parking spot held for someone: purple.
  reserved,

  /// Storage or parking spot in use: blue.
  occupied,

  /// Storage or parking spot low on supply: amber.
  lowStock,
}

/// Central source of truth for status colours.
///
/// Use [AppStatusTone.fill] with [Colors.white] text for solid status pills,
/// and [AppStatusTone.tintOf] / [AppStatusTone.labelOf] for the tinted chip
/// styles that intentionally keep a soft background.
abstract final class AppStatusColors {
  static const amber = AppPalette.warning;
  static const green = AppPalette.success;
  static const red = AppPalette.danger;
  static const blue = Color(0xFF1E40AF);
  static const purple = AppPalette.info;
  static const grey = AppPalette.mutedStrong;
  static const cyan = Color(0xFF0E7490);

  /// Fixed semantic fill for [tone]. Pair with [Colors.white] text.
  static Color fill(AppStatusTone tone) => tone.fill;

  /// Foreground for a soft/tinted chip in the current theme.
  static Color labelOf(BuildContext context, AppStatusTone tone) =>
      tone.labelOf(context);

  /// Background for a soft/tinted chip in the current theme.
  static Color tintOf(BuildContext context, AppStatusTone tone) =>
      tone.tintOf(context);

  /// Lightened foreground used on dark surfaces for tinted chips.
  static Color darkLabel(AppStatusTone tone) => switch (tone) {
    AppStatusTone.pending ||
    AppStatusTone.unpaid ||
    AppStatusTone.underReview ||
    AppStatusTone.expiringSoon ||
    AppStatusTone.invoiced ||
    AppStatusTone.lowStock =>
      const Color(0xFFFBBF24),
    AppStatusTone.approved ||
    AppStatusTone.confirmed ||
    AppStatusTone.paid ||
    AppStatusTone.active ||
    AppStatusTone.available =>
      const Color(0xFF34D399),
    AppStatusTone.rejected || AppStatusTone.overdue || AppStatusTone.failed =>
      const Color(0xFFF87171),
    AppStatusTone.completed ||
    AppStatusTone.inProgress ||
    AppStatusTone.occupied =>
      const Color(0xFF60A5FA),
    AppStatusTone.assigned || AppStatusTone.reserved =>
      const Color(0xFFC4B5FD),
    AppStatusTone.scheduled => const Color(0xFF67E8F9),
    AppStatusTone.cancelled ||
    AppStatusTone.expired ||
    AppStatusTone.neutral ||
    AppStatusTone.checkedOut =>
      AppPalette.darkMutedStrong,
  };
}

extension AppStatusToneX on AppStatusTone {
  /// Solid fill for this status; always use with [Colors.white] text.
  Color get fill => switch (this) {
    AppStatusTone.pending ||
    AppStatusTone.unpaid ||
    AppStatusTone.underReview ||
    AppStatusTone.expiringSoon ||
    AppStatusTone.invoiced ||
    AppStatusTone.lowStock =>
      AppStatusColors.amber,
    AppStatusTone.approved ||
    AppStatusTone.confirmed ||
    AppStatusTone.paid ||
    AppStatusTone.active ||
    AppStatusTone.available =>
      AppStatusColors.green,
    AppStatusTone.rejected ||
    AppStatusTone.overdue ||
    AppStatusTone.failed =>
      AppStatusColors.red,
    AppStatusTone.cancelled ||
    AppStatusTone.expired ||
    AppStatusTone.neutral ||
    AppStatusTone.checkedOut =>
      AppStatusColors.grey,
    AppStatusTone.completed ||
    AppStatusTone.inProgress ||
    AppStatusTone.occupied =>
      AppStatusColors.blue,
    AppStatusTone.assigned || AppStatusTone.reserved => AppStatusColors.purple,
    AppStatusTone.scheduled => AppStatusColors.cyan,
  };

  /// Foreground colour for a tinted badge in the ambient theme.
  Color labelOf(BuildContext context) =>
      AppThemeTokens.of(context).isDark
          ? AppStatusColors.darkLabel(this)
          : fill;

  /// Surface-blended tint for a badge in the ambient theme.
  Color tintOf(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Color.alphaBlend(
      fill.withValues(alpha: tokens.isDark ? 0.22 : 0.12),
      tokens.surface,
    );
  }
}
