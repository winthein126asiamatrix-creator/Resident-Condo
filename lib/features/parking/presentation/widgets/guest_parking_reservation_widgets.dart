import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_timezone.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/guest_parking_display_status.dart';
import '../../../../core/utils/condo_time.dart';

/// Status pill for a guest parking request.
///
/// Uses the display-only derivation; the raw backend state stays on the
/// request model and is never replaced here.
class GuestParkingRequestStatusPill extends StatelessWidget {
  const GuestParkingRequestStatusPill({required this.status, super.key});

  final GuestParkingDisplayStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status.kind) {
      GuestParkingDisplayStatusKind.upcoming => AppStatusTone.scheduled,
      GuestParkingDisplayStatusKind.checkedIn => AppStatusTone.active,
      GuestParkingDisplayStatusKind.overdue => AppStatusTone.overdue,
      GuestParkingDisplayStatusKind.expired => AppStatusTone.expired,
      GuestParkingDisplayStatusKind.checkedOut => AppStatusTone.checkedOut,
      GuestParkingDisplayStatusKind.cancelled => AppStatusTone.cancelled,
      GuestParkingDisplayStatusKind.rejected => AppStatusTone.rejected,
      GuestParkingDisplayStatusKind.invoiced => AppStatusTone.invoiced,
      GuestParkingDisplayStatusKind.other => AppStatusTone.neutral,
      GuestParkingDisplayStatusKind.unknown => AppStatusTone.neutral,
    };
    return AppStatusPill(
      label: status.label,
      color: tone.fill,
      textColor: Colors.white,
      dense: true,
    );
  }
}

/// One API-backed guest parking request, shared by the Parking page preview
/// and the full reservations list.
class GuestParkingRequestCard extends StatelessWidget {
  const GuestParkingRequestCard({
    required this.request,
    this.onTap,
    this.onCancel,
    super.key,
  });

  final GuestParkingRequestSummary request;
  final VoidCallback? onTap;

  /// Passed only when the backend's `can_cancel` is true.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final vehicle = [
      request.plateNumber,
      request.slot.isEmpty ? 'No slot assigned' : request.slot,
    ].where((part) => part.isNotEmpty).join('  ·  ');
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.visitorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              8.w.widthBox(),
              GuestParkingRequestStatusPill(
                status: GuestParkingDisplayStatus.resolve(
                  request,
                  now: DateTime.now(),
                ),
              ),
            ],
          ),
          8.h.heightBox(),
          Text(
            vehicle,
            style: TextStyle(color: tokens.mutedStrong, fontSize: 14.sp,fontWeight: .w500),
          ),
          3.h.heightBox(),
          Text(
            '${formatDateTime(request.visitFrom)}  →  '
            '${formatDateTime(request.visitTo)}',
            style: TextStyle(color: tokens.mutedStrong, fontSize: 14.sp,fontWeight: .w500),
          ),
          8.h.heightBox(),
          Row(
            children: [
              Text(
                'View details',
                style: TextStyle(
                  color: tokens.brand,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, size: 18, color: tokens.faint),
            ],
          ),
          if (onCancel != null) ...[
            12.h.heightBox(),
            AppOutlinedButton(
              onPressed: onCancel,
              label: 'Cancel request',
              icon: Icons.cancel_outlined,
              foregroundColor: AppPalette.danger,
          
            ),
          ],
        ],
      ),
    );
  }
}

/// Preserves the existing cancellation confirmation UI.
///
/// The two integrated APIs are GET-only and no cancellation endpoint is
/// verified yet, so nothing is mutated locally or announced as cancelled.
// Future<void> showGuestParkingRequestCancellation(BuildContext context) async {
//   final confirmed = await showAppConfirmDialog(
//     context,
//     title: 'Cancel guest parking request?',
//     message: 'The parking request will be released after the cancellation.',
//     confirmLabel: 'Cancel request',
//     destructive: true,
//   );
//   if (!confirmed || !context.mounted) return;
//   showAppFeedback(
//     context,
//     title: 'Cancellation unavailable',
//     message:
//         'Cancelling a parking request from the app is not available yet. '
//         'Please contact management.',
//     isError: false,
//   );
// }
Future<void> confirmCancelRequest(
    BuildContext context,
    GuestParkingRequestSummary  request,
  ) async {
    var reason = '';
    final ParkingController controller = Get.find<ParkingController>();
    await showAppFormDialog(
      context,
      title: 'Cancel parking request?',
      message: 'The request for ${request.plateNumber} will be cancelled.',
      icon: Icons.cancel_outlined,
      confirmLabel: 'Cancel request',
      pendingLabel: 'Cancelling…',
      // The field owns its controller, so it stays valid through the dialog's
      // exit animation.
      child: TextField(
        maxLength: 200,
        maxLines: 2,
        onChanged: (value) => reason = value,
        decoration: const InputDecoration(
          hintText: 'Reason (optional)',
        ),
      ),
      onConfirm: () async {
        final trimmed = reason.trim();
        final updated = await controller.cancelParkingRequest(
          request.id,
          reason: trimmed.isEmpty ? null : trimmed,
        );
        if (updated != null) return AppConfirmResult.success();
        return AppConfirmResult.failure(
          controller.requestCancelError.value ?? 'Unable to cancel.',
        );
      },
    );
  }

/// `yyyy-MM-dd HH:mm` in the condo timezone (Asia/Yangon).
///
/// Missing values render as a dash. Kept as the compact form used on cards.
String formatDateTime(DateTime? value) {
  if (value == null) return '–';
  final local = tz.TZDateTime.from(
    value.toUtc(),
    AppTimezone.locationFor(condoDisplayTimeZone),
  );
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')} '
      '$hour:$minute';
}
