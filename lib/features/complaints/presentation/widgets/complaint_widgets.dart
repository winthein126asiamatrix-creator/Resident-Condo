import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/complaint.dart';

AppStatusTone complaintStatusTone(ComplaintStatus status) => switch (status) {
  ComplaintStatus.submitted => AppStatusTone.pending,
  ComplaintStatus.inReview => AppStatusTone.underReview,
  ComplaintStatus.actionTaken => AppStatusTone.inProgress,
  ComplaintStatus.resolved => AppStatusTone.approved,
  ComplaintStatus.withdrawn => AppStatusTone.cancelled,
};

Color complaintStatusColor(ComplaintStatus status, AppThemeTokens tokens) =>
    complaintStatusTone(status).fill;

class ComplaintStatusPill extends StatelessWidget {
  const ComplaintStatusPill({
    required this.status,
    this.dense = true,
    super.key,
  });

  final ComplaintStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return AppStatusPill(
      label: status.label,
      color: complaintStatusTone(status).fill,
      textColor: Colors.white,
      dense: dense,
    );
  }
}
