import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../controllers/parking_controller.dart';

/// One Guest Vehicle Parking reservation, shared by the Parking page preview
/// and the full reservations list so the two surfaces cannot drift.
///
/// The resident can only cancel a reservation that has not been checked in;
/// check-in and check-out are Admin Panel actions and never appear here.
class GuestParkingReservationCard extends StatelessWidget {
  const GuestParkingReservationCard({
    required this.controller,
    required this.reservation,
    super.key,
  });

  final ParkingController controller;
  final GuestParkingReservation reservation;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final cancellable =
        reservation.status == GuestParkingReservationStatus.reserved;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reservation.visitorName,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              AppStatusPill(
                label: reservation.status.label,
                color:
                    reservation.status ==
                        GuestParkingReservationStatus.checkedIn
                    ? AppPalette.success
                    : (reservation.status ==
                              GuestParkingReservationStatus.cancelled
                          ? AppPalette.danger
                          : AppPalette.warning),
                dense: true,
              ),
            ],
          ),
          8.h.heightBox(),
          Text(
            '${reservation.licensePlate}  · ${reservation.spotLabel}',
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          3.h.heightBox(),
          Text(
            '${formatDateTime(reservation.arrivalAt)}  →  '
            '${formatDateTime(reservation.expectedDepartureAt)}',
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          if (reservation.isOverdue) ...[
            3.h.heightBox(),
            Text(
              'Overdue: the expected departure has passed.',
              style: TextStyle(
                color: AppPalette.warning,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (cancellable) ...[
            12.h.heightBox(),
            AppOutlinedButton(
              onPressed: controller.isSubmitting.value
                  ? null
                  : () => _cancel(context),
              label: 'Cancel reservation',
              icon: Icons.cancel_outlined,
              foregroundColor: AppPalette.danger,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _cancel(BuildContext context) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel guest parking reservation?',
      message:
          'The reservation for ${reservation.licensePlate} will be released.',
      confirmLabel: 'Cancel reservation',
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    final updated = await controller.cancelGuestParkingReservation(
      reservation.id,
    );
    if (!context.mounted) {
      return;
    }
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to cancel' : 'Reservation cancelled',
      message: updated == null
          ? (controller.errorMessage.value ?? 'Please try again.')
          : 'The reservation has been cancelled.',
      isError: updated == null,
    );
  }
}

/// `yyyy-MM-dd HH:mm` in UTC, matching the parking API instant convention.
String formatDateTime(DateTime value) {
  final utc = value.toUtc();
  final hour = utc.hour.toString().padLeft(2, '0');
  final minute = utc.minute.toString().padLeft(2, '0');
  return '${utc.year}-${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')} '
      '$hour:$minute';
}
