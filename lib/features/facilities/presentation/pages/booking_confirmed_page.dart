import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_reservation_status.dart';
import '../widgets/reservation_status_badge.dart';

/// Result shown once a reservation request has been accepted by the backend.
class BookingConfirmedPage extends StatelessWidget {
  const BookingConfirmedPage({required this.reservation, super.key});

  final FacilityReservation reservation;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final approved =
        FacilityReservationStatus.fromLabel(reservation.status) ==
        FacilityReservationStatus.approved;
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Request Submitted',
        subtitle: approved
            ? 'Your booking is confirmed'
            : 'Waiting for management approval',
        onBack: () => Get.offAllNamed(AppRoutes.home),
      ),
      body: ListView(
        key: const Key('booking-confirmed-scroll'),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          26,
          AppSpacing.gutter,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: tokens.brandTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                approved
                    ? Icons.check_rounded
                    : Icons.hourglass_top_rounded,
                color: tokens.brand,
                size: 44,
              ),
            ),
          ),
          22.h.heightBox(),
          Text(
            approved ? 'Reservation Approved' : 'Reservation Pending',
            key: const Key('booking-confirmed-title'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.w700,
              color: tokens.ink,
            ),
          ),
          8.h.heightBox(),
          Text(
            approved
                ? 'Your reservation has been confirmed.'
                : 'Your request has been submitted. Management will review availability and capacity before confirming it.',
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.muted, height: 1.4),
          ),
          26.h.heightBox(),
          AppCard(
            key: const Key('booking-confirmed-summary'),
            child: Column(
              children: [
                AppLabelValueRow(
                  label: 'Facility',
                  value: reservation.facilityName,
                  emphasize: true,
                ),
                AppLabelValueRow(
                  label: 'Date',
                  value: AppDates.formatLong(AppDates.parse(reservation.date)),
                ),
                AppLabelValueRow(label: 'Time', value: reservation.time),
                AppLabelValueRow(
                  label: 'Guests',
                  value: '${reservation.guestCount}',
                ),
                AppLabelValueRow(
                  label: 'Duration',
                  value: reservation.durationLabel,
                ),
                AppLabelValueRow(
                  label: 'Timezone',
                  value: reservation.timezone,
                ),
                AppLabelValueRow(
                  label: 'Status',
                  valueWidget: Align(
                    alignment: Alignment.centerRight,
                    child: ReservationStatusBadge(reservation: reservation),
                  ),
                ),
                if (reservation.id.isNotEmpty)
                  AppLabelValueRow(
                    label: 'Reservation',
                    value: '#${reservation.id}',
                  ),
              ],
            ),
          ),
          22.h.heightBox(),
          AppPrimaryAction(
            key: const Key('booking-confirmed-done'),
            onPressed: () => Get.offAllNamed(AppRoutes.myReservations),
            label: 'View My Reservations',
            icon: Icons.event_note_rounded,
          ),
          12.h.heightBox(),
          Center(
            child: TextButton.icon(
              key: const Key('booking-confirmed-facilities'),
              onPressed: () => Get.offAllNamed(AppRoutes.home),
              icon: const Icon(Icons.event_available_rounded, size: 18),
              label: const Text('Back to Facilities'),
              style: TextButton.styleFrom(foregroundColor: tokens.brand),
            ),
          ),
          if (reservation.rejectionReason != null) ...[
            16.h.heightBox(),
            AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppPalette.danger,
                  ),
                  8.w.widthBox(),
                  Expanded(
                    child: Text(
                      reservation.rejectionReason!,
                      style: TextStyle(color: AppPalette.danger, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
