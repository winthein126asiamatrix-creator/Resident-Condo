import 'package:flutter/widgets.dart';

import '../theme/app_font_sizes.dart';
import '../theme/app_text_scaler.dart';

/// Applies the resident's font-size preference on top of the device's
/// accessibility text scaling for the whole subtree.
///
/// Placed above the navigator, so every route, dialog and bottom sheet inherits
/// it. At the default size it changes nothing.
class AppFontSizeScope extends StatelessWidget {
  const AppFontSizeScope({
    required this.fontSize,
    required this.child,
    super.key,
  });

  final double fontSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (fontSize == AppFontSizes.defaultValue) {
      return child;
    }
    final device = MediaQuery.textScalerOf(context);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: AppTextScaler(device: device, fontSize: fontSize),
      ),
      child: child,
    );
  }
}
