import 'package:flutter/material.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/visitor_display_status.dart';

/// Colour for a resident-facing Visitor status.
Color visitorStatusColor(
  BuildContext context,
  VisitorDisplayStatus status,
) {
  final tokens = AppThemeTokens.of(context);
  return switch (status.kind) {
    VisitorDisplayStatusKind.upcoming => AppPalette.info,
    VisitorDisplayStatusKind.checkedIn => AppPalette.success,
    VisitorDisplayStatusKind.overdue => AppPalette.danger,
    VisitorDisplayStatusKind.expired => AppPalette.warning,
    VisitorDisplayStatusKind.checkedOut => tokens.surfaceMuted,
    VisitorDisplayStatusKind.cancelled => AppPalette.danger,
    VisitorDisplayStatusKind.draft => AppPalette.info,
    VisitorDisplayStatusKind.unknown ||
    VisitorDisplayStatusKind.other => tokens.surfaceMuted,
    VisitorDisplayStatusKind.hidden => tokens.surfaceMuted,
  };
}

/// Status pill for a Visitor.
///
/// Renders nothing when the display rule hides the backend state (currently
/// `submitted` before its visit ends).
class VisitorStatusBadge extends StatelessWidget {
  const VisitorStatusBadge({
    required this.status,
    this.dense = false,
    super.key,
  });

  final VisitorDisplayStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final label = status.label;
    if (label == null) return const SizedBox.shrink();
    return AppStatusPill(
      label: label,
      color: visitorStatusColor(context, status),
      textColor: Colors.white,
      dense: dense,
    );
  }
}
