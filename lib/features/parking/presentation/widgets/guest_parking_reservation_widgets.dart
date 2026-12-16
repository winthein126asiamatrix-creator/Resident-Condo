import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/guest_parking_request.dart';

/// Status pill for a guest parking request.
///
/// The backend state is mapped to a display label here; unknown future values
/// render as `Unknown` rather than being treated as confirmed.
class GuestParkingRequestStatusPill extends StatelessWidget {
  const GuestParkingRequestStatusPill({required this.state, super.key});

  final GuestParkingRequestState state;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final color = switch (state) {
      GuestParkingRequestState.pending => AppPalette.warning,
      GuestParkingRequestState.confirm => AppPalette.success,
      GuestParkingRequestState.rejected => AppPalette.danger,
      GuestParkingRequestState.cancel => tokens.surfaceMuted,
      GuestParkingRequestState.unknown => tokens.surfaceMuted,
    };
    return AppStatusPill(label: state.label, color: color, dense: true);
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
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              8.w.widthBox(),
              GuestParkingRequestStatusPill(state: request.state),
            ],
          ),
          8.h.heightBox(),
          Text(
            vehicle,
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          3.h.heightBox(),
          Text(
            '${formatDateTime(request.visitFrom)}  →  '
            '${formatDateTime(request.visitTo)}',
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          8.h.heightBox(),
          Row(
            children: [
              Text(
                'View details',
                style: TextStyle(
                  color: tokens.brand,
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w800,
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
Future<void> showGuestParkingRequestCancellation(BuildContext context) async {
  final confirmed = await showAppConfirmDialog(
    context,
    title: 'Cancel guest parking request?',
    message: 'The parking request will be released after the cancellation.',
    confirmLabel: 'Cancel request',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  showAppFeedback(
    context,
    title: 'Cancellation unavailable',
    message:
        'Cancelling a parking request from the app is not available yet. '
        'Please contact management.',
    isError: false,
  );
}

/// `yyyy-MM-dd HH:mm` in UTC, matching the parking API instant convention.
/// Missing values render as a dash.
String formatDateTime(DateTime? value) {
  if (value == null) return '–';
  final utc = value.toUtc();
  final hour = utc.hour.toString().padLeft(2, '0');
  final minute = utc.minute.toString().padLeft(2, '0');
  return '${utc.year}-${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')} '
      '$hour:$minute';
}
