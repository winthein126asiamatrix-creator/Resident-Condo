import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';

/// Compact tinted badge for dashboard list rows.
///
/// Recognised status labels use the shared [AppStatusTone] colours. Labels that
/// are not statuses (for example announcement categories) keep the neutral
/// brand treatment instead of borrowing a semantic status colour.
class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final tone = _toneFor(label);
    final color = tone == null ? tokens.brand : tone.labelOf(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tone == null
            ? tokens.brandOnDark
            : tone.tintOf(context),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  AppStatusTone? _toneFor(String value) {
    return switch (value.trim().toLowerCase()) {
      'paid' => AppStatusTone.paid,
      'approved' || 'confirmed' => AppStatusTone.approved,
      'pending' || 'pending review' => AppStatusTone.pending,
      'in progress' => AppStatusTone.inProgress,
      'in review' || 'under review' || 'appeal submitted' =>
        AppStatusTone.underReview,
      'rejected' => AppStatusTone.rejected,
      'overdue' || 'urgent' => AppStatusTone.overdue,
      'cancelled' || 'canceled' || 'expired' => AppStatusTone.cancelled,
      'completed' => AppStatusTone.completed,
      'upcoming' => AppStatusTone.scheduled,
      _ => null,
    };
  }
}
