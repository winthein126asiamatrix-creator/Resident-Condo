import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking.dart';
import 'slot_request_widgets.dart';

/// One monthly parking rental request from `GET /parking/rentals`.
///
/// The nullable slot fields are rendered only when the backend has assigned a
/// slot: a submitted request has none, and showing a placeholder slot would be
/// inventing information.
class RentalRequestCard extends StatelessWidget {
  const RentalRequestCard({required this.request, super.key});

  final ParkingSlotRequest request;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final slotName = request.slotName?.trim() ?? '';
    final name = request.name.trim();

    return AppCard(
      key: Key('rental-request-card-${request.id}'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tokens.brandTint,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Icons.key_rounded, color: tokens.brand, size: 20),
              ),
              10.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name.isEmpty ? 'Monthly parking' : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
              8.w.widthBox(),
              RentalStatusPill(status: request.status),
            ],
          ),
          10.h.heightBox(),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              // Only an assigned rental has a slot: submitted requests have
              // neither a slot id nor a slot name.
              if (slotName.isNotEmpty)
                _RentalMeta(icon: Icons.local_parking_rounded, text: slotName),
              _RentalMeta(
                icon: Icons.event_rounded,
                text: 'Start ${AppDates.format(request.startDate)}',
              ),
              _RentalMeta(
                icon: Icons.event_busy_rounded,
                text: 'End ${AppDates.format(request.endDate)}',
              ),
              _RentalMeta(
                icon: Icons.timelapse_rounded,
                text: '${request.durationMonths} months',
              ),
              _RentalMeta(
                icon: Icons.payments_outlined,
                text:
                    'Monthly fee ${AppFormatters.currency(request.monthlyFee)}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Status pill for a rental request, using the shared status colours with a
/// readable tinted background.
class RentalStatusPill extends StatelessWidget {
  const RentalStatusPill({required this.status, super.key});

  final ParkingSlotRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final color = slotRequestStatusColor(status);
    return AppStatusPill(
      label: status.label,
      color: color.withValues(alpha: 0.12),
      textColor: color,
      dense: true,
    );
  }
}

class _RentalMeta extends StatelessWidget {
  const _RentalMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 13, color: tokens.muted),
        4.w.widthBox(),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: tokens.muted, fontSize: 10.5.sp),
          ),
        ),
      ],
    );
  }
}
