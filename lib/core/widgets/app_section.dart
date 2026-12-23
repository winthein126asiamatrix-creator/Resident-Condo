import 'package:flutter/material.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme_tokens.dart';

import 'app_card.dart';

/// Section title with optional count chip and trailing action.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    required this.title,
    this.count,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    // Wrap instead of Row: at large font sizes the trailing action moves to
    // its own line instead of overflowing the header.
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800, color: tokens.ink),
              ),
              8.widthBox(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: tokens.brandTint,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: tokens.brand,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
    
  }
}
/// Two column label / value row reused by the detail pages.
class AppLabelValueRow extends StatelessWidget {
  const AppLabelValueRow({
    required this.label,
    this.value,
    this.valueWidget,
    this.emphasize = false,
    super.key,
  });

  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: .spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: emphasize ? tokens.ink : tokens.muted,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
          valueWidget ??
              Flexible(
                child: Text(
                  value ?? '',
                  style: TextStyle(
                    
                    fontWeight: FontWeight.w800,
                    color:  tokens.ink,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Titled card wrapper: `AppSectionCard(title: ..., child: ...)`.
class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    required this.title,
    required this.child,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.sp,
              color: tokens.ink,
            ),
          ),
          if (subtitle != null) ...[
            4.h.heightBox(),
            Text(
              subtitle!,
              style: TextStyle(color: tokens.muted, fontSize: 14.sp),
            ),
          ],
          10.h.heightBox(),
          child,
        ],
      ),
    );
  }
}
