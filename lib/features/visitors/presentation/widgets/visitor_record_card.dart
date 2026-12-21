import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/condo_time.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking_visitor.dart';
/// Status colour for a visitor state.
Color visitorStateColor(BuildContext context, String stateValue) {
  final tokens = AppThemeTokens.of(context);
  return switch (stateValue.trim().toLowerCase()) {
    'submitted' => AppPalette.success,
    'cancelled' => AppPalette.danger,
    'draft' => AppPalette.warning,
    _ => tokens.surfaceMuted,
  };
}

/// One visitor record, used by the visitor list.
class VisitorRecordCard extends StatelessWidget {
  const VisitorRecordCard({required this.visitor, this.onTap, super.key});

  final VisitorSummary visitor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final plate = visitor.plateNumber;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  visitor.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              8.w.widthBox(),
              AppStatusPill(
                label: visitor.stateLabel,
                color: visitorStateColor(context, visitor.stateValue),
                dense: true,
              ),
            ],
          ),
          if (visitor.reference.isNotEmpty) ...[
            3.h.heightBox(),
            Text(
              visitor.reference,
              style: TextStyle(color: tokens.muted, fontSize: 11.sp),
            ),
          ],
          3.h.heightBox(),
          Text(
            plate == null || plate.isEmpty ? 'No vehicle' : plate,
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          if (visitor.visitFrom != null || visitor.visitTo != null) ...[
            3.h.heightBox(),
            Text(
              '${formatCondoTimeOrDash(visitor.visitFrom)}  ?  '
              '${formatCondoTimeOrDash(visitor.visitTo)}',
              style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
            ),
          ],
          if (visitor.parkingRequestId != null) ...[
            3.h.heightBox(),
            Text(
              'Parking request #${visitor.parkingRequestId}',
              style: TextStyle(color: tokens.muted, fontSize: 11.sp),
            ),
          ],
        ],
      ),
    );
  }
}
