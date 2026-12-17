import 'package:flutter/widgets.dart';

import 'app_font_sizes.dart';

/// Composes the device's accessibility text scaler with the resident's chosen
/// font size.
///
/// The device scaler is multiplied, never replaced, so the phone's
/// accessibility setting keeps working. The result is clamped to
/// [AppFontSizes.min] so no text renders below 12sp at any setting.
@immutable
class AppTextScaler extends TextScaler {
  const AppTextScaler({required this.device, required this.fontSize});

  /// The scaler the platform/MediaQuery provides.
  final TextScaler device;

  /// The resident's chosen base size, in sp.
  final double fontSize;

  double get factor => AppFontSizes.factorFor(fontSize);

  @override
  double scale(double fontSize) {
    final scaled = device.scale(fontSize) * factor;
    return scaled < AppFontSizes.min ? AppFontSizes.min : scaled;
  }

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => device.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is AppTextScaler &&
      other.device == device &&
      other.fontSize == fontSize;

  @override
  int get hashCode => Object.hash(device, fontSize, 1);
}
