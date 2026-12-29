import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme_tokens.dart';

/// Coloured pill used for statuses across the new modules.
class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    required this.label,
    this.color,
    this.icon,
    this.textColor,
    this.dense = false,
    super.key,
  });

  final String label;
  final Color? color;
  final Color? textColor;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: 5),
      decoration: BoxDecoration(
        color: color ?? tokens.brandOnDark,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 12 : 14, color: textColor ?? color),
            4.w.widthBox(),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor ?? tokens.brand,
              fontSize: dense ? 12.sp : 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small tinted icon container used at the start of list rows.
class AppIconTile extends StatelessWidget {
  const AppIconTile({
    required this.icon,
    required this.color,
    this.size = 42,
    super.key,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: Icon(icon, size: size * 0.5),
    );
  }
}

/// Primary green hero panel used at the top of the new feature pages.
class AppHeroPanel extends StatelessWidget {
  const AppHeroPanel({
    required this.title,
    required this.subtitle,
    this.icon,
    this.trailing,
    this.leading,
    this.footnote,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Widget? leading;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.brand,
        borderRadius: BorderRadius.circular(22.r),
        boxShadow: tokens.heroShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(17.r),
                  ),
                  child: Icon(icon, color: tokens.brandOnDark, size: 27),
                ),
                14.w.widthBox(),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tokens.brandOnDark,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    6.h.heightBox(),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: tokens.brandOnDark,
                        fontSize: 15.sp,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (leading != null) ...[18.h.heightBox(), leading!],
          if (footnote != null) ...[
            14.h.heightBox(),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: tokens.brandOnDark,
                  size: 15,
                ),
                6.w.widthBox(),
                Expanded(
                  child: Text(
                    footnote!,
                    style: TextStyle(
                      color: tokens.brandOnDarkMuted,
                      fontSize: 14.sp,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
