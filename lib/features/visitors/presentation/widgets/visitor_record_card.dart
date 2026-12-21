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
    'cancelled' || 'canceled' => AppPalette.danger,
    'draft' => AppPalette.warning,
    _ => tokens.surfaceMuted,
  };
}

/// One visitor record, used by the Visitor list pages.
class VisitorRecordCard extends StatelessWidget {
  const VisitorRecordCard({required this.visitor, this.onTap, super.key});

  final VisitorSummary visitor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final plate = (visitor.plateNumber ?? '').trim();
    final vehicleDetails = <String>[
      if ((visitor.vehicleBrand ?? '').trim().isNotEmpty) visitor.vehicleBrand!,
      if ((visitor.vehicleModel ?? '').trim().isNotEmpty) visitor.vehicleModel!,
      if ((visitor.vehicleColor ?? '').trim().isNotEmpty) visitor.vehicleColor!,
    ].join(' · ');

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
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.sp,
                  ),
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
            4.h.heightBox(),
            Text(
              visitor.reference,
              style: TextStyle(
                color: tokens.muted,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (visitor.hostUnit.isNotEmpty) ...[
            5.h.heightBox(),
            _InfoLine(
              icon: Icons.home_work_outlined,
              text: visitor.hostUnit,
            ),
          ],
          if (visitor.visitFrom != null || visitor.visitTo != null) ...[
            5.h.heightBox(),
            _InfoLine(
              icon: Icons.schedule_rounded,
              text:
                  '${formatCondoTimeOrDash(visitor.visitFrom)}  →  '
                  '${formatCondoTimeOrDash(visitor.visitTo)}',
            ),
          ],
          if (visitor.hasVehicle) ...[
            8.h.heightBox(),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: tokens.canvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.directions_car_outlined,
                    size: 16,
                    color: tokens.brand,
                  ),
                  8.w.widthBox(),
                  Expanded(
                    child: Text(
                      plate.isEmpty ? 'Registered vehicle' : plate,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (vehicleDetails.isNotEmpty)
                    Flexible(
                      child: Text(
                        vehicleDetails,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 11.sp,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (visitor.parkingRequestId != null) ...[
            6.h.heightBox(),
            Text(
              'Parking request #${visitor.parkingRequestId}'
              '${(visitor.parkingState ?? '').isEmpty ? '' : ' · ${visitor.parkingState}'}',
              style: TextStyle(color: tokens.muted, fontSize: 11.sp),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        Icon(icon, size: 14, color: tokens.muted),
        6.w.widthBox(),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
        ),
      ],
    );
  }
}
