import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/rules.dart';

AppStatusTone violationStatusTone(ViolationStatus status) => switch (status) {
  ViolationStatus.open => AppStatusTone.overdue,
  ViolationStatus.appealed => AppStatusTone.underReview,
  ViolationStatus.appealApproved => AppStatusTone.approved,
  ViolationStatus.appealRejected => AppStatusTone.rejected,
  ViolationStatus.paid => AppStatusTone.paid,
  ViolationStatus.closed => AppStatusTone.cancelled,
};

Color violationStatusColor(ViolationStatus status) =>
    violationStatusTone(status).fill;

class ViolationStatusPill extends StatelessWidget {
  const ViolationStatusPill({
    required this.status,
    this.dense = true,
    super.key,
  });

  final ViolationStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return AppStatusPill(
      label: status.label,
      color: violationStatusTone(status).fill,
      textColor: Colors.white,
      dense: dense,
    );
  }
}

AppStatusTone appealStatusTone(AppealStatus status) => switch (status) {
  AppealStatus.pending => AppStatusTone.pending,
  AppealStatus.underReview => AppStatusTone.underReview,
  AppealStatus.approved => AppStatusTone.approved,
  AppealStatus.rejected => AppStatusTone.rejected,
  AppealStatus.withdrawn => AppStatusTone.cancelled,
};

Color appealStatusColor(AppealStatus status, AppThemeTokens tokens) =>
    appealStatusTone(status).fill;

class AppealStatusPill extends StatelessWidget {
  const AppealStatusPill({required this.status, super.key});

  final AppealStatus status;

  @override
  Widget build(BuildContext context) {
    return AppStatusPill(
      label: status.label,
      color: appealStatusTone(status).fill,
      textColor: Colors.white,
      dense: true,
    );
  }
}

IconData ruleCategoryIcon(RuleCategory category) {
  switch (category) {
    case RuleCategory.noise:
      return Icons.volume_up_outlined;
    case RuleCategory.parking:
      return Icons.local_parking_rounded;
    case RuleCategory.pets:
      return Icons.pets_outlined;
    case RuleCategory.appearance:
      return Icons.home_work_outlined;
    case RuleCategory.waste:
      return Icons.delete_outline_rounded;
    case RuleCategory.safety:
      return Icons.health_and_safety_outlined;
    case RuleCategory.commonAreas:
      return Icons.chair_outlined;
  }
}
