import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_tokens.dart';

/// Network image for a facility, taken from the API's `image_url`.
///
/// The API does not guarantee an image, so a missing or failed image falls back
/// to the same branded apartment placeholder used across the Facilities
/// screens. No bundled demo photos are used.
class FacilityImage extends StatelessWidget {
  const FacilityImage({
    super.key,
    this.imageUrl,
    this.fit = BoxFit.cover,
    this.fallbackIconSize = 44,
  });

  final String? imageUrl;
  final BoxFit fit;
  final double fallbackIconSize;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    if (url.isEmpty) return _fallback(context);
    return Image.network(
      url,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return ColoredBox(
      color: tokens.brand,
      child: Center(
        child: Icon(
          Icons.apartment_rounded,
          color: Colors.white70,
          size: fallbackIconSize,
        ),
      ),
    );
  }
}
