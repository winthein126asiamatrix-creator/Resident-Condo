import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking.dart';
import '../controllers/parking_controller.dart';

/// `HH:mm` rendered as `hh:mm AM/PM`, matching the rest of the booking UI.
String parkingTimeLabel(String value) {
  final minutes = VisitorParkingRules.minutesOfDay(value);
  if (minutes == null) return value;
  final hour = minutes ~/ 60;
  final minute = minutes % 60;
  final period = hour >= 12 ? 'PM' : 'AM';
  final display = hour % 12 == 0 ? 12 : hour % 12;
  return '${display.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')} $period';
}

IconData _vehicleIcon(ResidentVehicleType type) => switch (type) {
  ResidentVehicleType.car => Icons.directions_car_outlined,
  ResidentVehicleType.motorcycle => Icons.two_wheeler,
  ResidentVehicleType.van => Icons.airport_shuttle,
};

Color _requestStatusColor(VisitorRequestStatus status, AppThemeTokens tokens) {
  return switch (status) {
    VisitorRequestStatus.pending => AppPalette.warning,
    VisitorRequestStatus.approved => tokens.brand,
    VisitorRequestStatus.active => AppPalette.success,
    VisitorRequestStatus.completed => tokens.muted,
    VisitorRequestStatus.cancelled => tokens.faint,
    VisitorRequestStatus.rejected => AppPalette.danger,
    VisitorRequestStatus.expired => tokens.faint,
  };
}

class VisitorStatusPill extends StatelessWidget {
  const VisitorStatusPill({required this.status, super.key});

  final VisitorRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final color = _requestStatusColor(status, tokens);
    return AppStatusPill(
      label: status.label,
      color: color.withValues(alpha: 0.12),
      textColor: color,
      dense: true,
    );
  }
}

/// Soft info callout used for the management notes.
class ParkingInfoNote extends StatelessWidget {
  const ParkingInfoNote({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 15, color: tokens.brand),
          8.w.widthBox(),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: tokens.mutedStrong,
                fontSize: 11.5.sp,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact empty state matching the Parking cards.
class ParkingEmptyState extends StatelessWidget {
  const ParkingEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.brandTint,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: tokens.brand),
          ),
          12.h.heightBox(),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.ink,
              fontSize: 14.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          4.h.heightBox(),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.muted, fontSize: 12.sp, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class ParkingSlotCard extends StatelessWidget {
  const ParkingSlotCard({required this.slot, super.key});

  final ParkingSlot slot;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.brand.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: Text(
                'P',
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  slot.number,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                3.h.heightBox(),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.location_on_outlined,
                      size: 13,
                      color: tokens.muted,
                    ),
                    3.w.widthBox(),
                    Flexible(
                      child: Text(
                        slot.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 11.5.sp,
                        ),
                      ),
                    ),
                  ],
                ),
                if (slot.note.trim().isNotEmpty) ...<Widget>[
                  4.h.heightBox(),
                  Text(
                    slot.note,
                    style: TextStyle(color: tokens.faint, fontSize: 10.5.sp),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ResidentVehicleCard extends StatelessWidget {
  const ResidentVehicleCard({
    required this.vehicle,
    required this.onTap,
    super.key,
  });

  final ResidentVehicle vehicle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.brandTint,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              _vehicleIcon(vehicle.type),
              color: tokens.brand,
              size: 24,
            ),
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        vehicle.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.ink,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (vehicle.isPrimary) ...<Widget>[
                      6.w.widthBox(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.brand.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          'Primary',
                          style: TextStyle(
                            color: tokens.brand,
                            fontSize: 9.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                3.h.heightBox(),
                Text(
                  vehicle.licensePlate,
                  style: TextStyle(
                    color: tokens.mutedStrong,
                    fontSize: 12.sp,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                3.h.heightBox(),
                Text(
                  '${vehicle.type.label} · ${vehicle.color}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                ),
              ],
            ),
          ),
          4.w.widthBox(),
          Icon(Icons.chevron_right_rounded, color: tokens.faint, size: 20),
        ],
      ),
    );
  }
}

class VisitorRequestCard extends StatelessWidget {
  const VisitorRequestCard({
    required this.request,
    required this.onTap,
    super.key,
  });

  final VisitorParkingRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      request.visitorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    2.h.heightBox(),
                    Text(
                      '${request.licensePlate} · ${request.vehicleType.label}',
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              8.w.widthBox(),
              VisitorStatusPill(status: request.status),
            ],
          ),
          10.h.heightBox(),
          Wrap(
            spacing: 14,
            runSpacing: 5,
            children: <Widget>[
              _RequestMeta(
                icon: Icons.calendar_today_outlined,
                text: AppDates.format(request.visitDate),
              ),
              _RequestMeta(
                icon: Icons.schedule_rounded,
                text:
                    '${parkingTimeLabel(request.startTime)} – '
                    '${parkingTimeLabel(request.endTime)}',
              ),
              _RequestMeta(
                icon: Icons.local_parking_rounded,
                text: request.assignedSlot ?? 'Slot pending',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RequestMeta extends StatelessWidget {
  const _RequestMeta({required this.icon, required this.text});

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
        Text(
          text,
          style: TextStyle(color: tokens.muted, fontSize: 10.5.sp),
        ),
      ],
    );
  }
}

/// Read-only summary shared by the confirmation step and the request sheet.
class VisitorRequestSummary extends StatelessWidget {
  const VisitorRequestSummary({
    required this.request,
    this.showStatus = false,
    super.key,
  });

  final VisitorParkingRequest request;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final assigned = request.assignedSlot?.trim() ?? '';
    return Column(
      children: <Widget>[
        if (showStatus) ...<Widget>[
          AppSectionCard(
            title: 'Status',
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Current status',
                    style: TextStyle(
                      color: AppThemeTokens.of(context).muted,
                      fontSize: 13.sp,
                    ),
                  ),
                ),
                VisitorStatusPill(status: request.status),
              ],
            ),
          ),
          12.h.heightBox(),
        ],
        AppSectionCard(
          title: 'Visitor',
          child: Column(
            children: <Widget>[
              AppLabelValueRow(label: 'Name', value: request.visitorName),
              AppLabelValueRow(label: 'Phone', value: request.phone),
              if (request.purpose.trim().isNotEmpty)
                AppLabelValueRow(label: 'Purpose', value: request.purpose),
            ],
          ),
        ),
        12.h.heightBox(),
        AppSectionCard(
          title: 'Vehicle',
          child: Column(
            children: <Widget>[
              AppLabelValueRow(label: 'Type', value: request.vehicleType.label),
              AppLabelValueRow(
                label: 'Brand / Model',
                value: request.brandModel,
              ),
              AppLabelValueRow(label: 'Color', value: request.color),
              AppLabelValueRow(
                label: 'License plate',
                value: request.licensePlate,
              ),
            ],
          ),
        ),
        12.h.heightBox(),
        AppSectionCard(
          title: 'Schedule',
          child: Column(
            children: <Widget>[
              AppLabelValueRow(
                label: 'Date',
                value: AppDates.format(request.visitDate),
              ),
              AppLabelValueRow(
                label: 'Time',
                value:
                    '${parkingTimeLabel(request.startTime)} – '
                    '${parkingTimeLabel(request.endTime)}',
              ),
              if (showStatus)
                AppLabelValueRow(
                  label: 'Assigned slot',
                  value: assigned.isEmpty ? 'Awaiting assignment' : assigned,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showVehicleDetailsSheet(
  BuildContext context, {
  required ResidentVehicle vehicle,
  required List<ParkingSlot> slots,
  required String unitLabel,
}) {
  final tokens = AppThemeTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    builder: (_) => _VehicleDetailsSheet(
      vehicle: vehicle,
      slots: slots,
      unitLabel: unitLabel,
    ),
  );
}

Future<void> showVisitorRequestDetailsSheet(
  BuildContext context, {
  required ParkingController controller,
  required String requestId,
}) {
  final tokens = AppThemeTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    builder: (_) => _VisitorRequestDetailsSheet(
      controller: controller,
      requestId: requestId,
    ),
  );
}

class _VehicleDetailsSheet extends StatelessWidget {
  const _VehicleDetailsSheet({
    required this.vehicle,
    required this.slots,
    required this.unitLabel,
  });

  final ResidentVehicle vehicle;
  final List<ParkingSlot> slots;
  final String unitLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final slotNumbers = slots.map((slot) => slot.number).join(', ');
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const _SheetHandle(),
            12.h.heightBox(),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Vehicle Details',
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const _SheetCloseButton(),
              ],
            ),
            16.h.heightBox(),
            Center(
              child: Column(
                children: <Widget>[
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: tokens.brandTint,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Icon(
                      _vehicleIcon(vehicle.type),
                      size: 36,
                      color: tokens.brand,
                    ),
                  ),
                  10.h.heightBox(),
                  Text(
                    vehicle.displayName,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  5.h.heightBox(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceMuted,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      vehicle.licensePlate,
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 12.sp,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (vehicle.isPrimary) ...<Widget>[
                    6.h.heightBox(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.star_rounded, size: 14, color: tokens.brand),
                        3.w.widthBox(),
                        Text(
                          'Primary vehicle',
                          style: TextStyle(
                            color: tokens.brand,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            16.h.heightBox(),
            AppSectionCard(
              title: 'Vehicle information',
              child: Column(
                children: <Widget>[
                  AppLabelValueRow(label: 'Type', value: vehicle.type.label),
                  AppLabelValueRow(label: 'Color', value: vehicle.color),
                  if (vehicle.year.trim().isNotEmpty)
                    AppLabelValueRow(label: 'Year', value: vehicle.year),
                  AppLabelValueRow(label: 'Registered to', value: unitLabel),
                  AppLabelValueRow(
                    label: 'Can park in',
                    value: slotNumbers.isEmpty
                        ? 'No slots assigned'
                        : slotNumbers,
                  ),
                ],
              ),
            ),
            12.h.heightBox(),
            const ParkingInfoNote(
              text:
                  'Vehicle information is managed by condominium management. '
                  'Contact management to request changes.',
            ),
          ],
        ),
      ),
    );
  }
}

class _VisitorRequestDetailsSheet extends StatelessWidget {
  const _VisitorRequestDetailsSheet({
    required this.controller,
    required this.requestId,
  });

  final ParkingController controller;
  final String requestId;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final request = controller.requestById(requestId);
      if (request == null) return const SizedBox.shrink();
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const _SheetHandle(),
              12.h.heightBox(),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Request Details',
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const _SheetCloseButton(),
                ],
              ),
              16.h.heightBox(),
              VisitorRequestSummary(request: request, showStatus: true),
              if (request.status.isCancellable) ...<Widget>[
                16.h.heightBox(),
                AppOutlinedButton(
                  label: controller.isSubmitting.value
                      ? 'Cancelling…'
                      : 'Cancel Request',
                  icon: Icons.cancel_outlined,
                  foregroundColor: AppPalette.danger,
                  onPressed: controller.isSubmitting.value
                      ? null
                      : () => _cancel(context, request),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  Future<void> _cancel(
    BuildContext context,
    VisitorParkingRequest request,
  ) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel parking request?',
      message:
          'The request for ${request.visitorName} on '
          '${AppDates.format(request.visitDate)} will be cancelled.',
      confirmLabel: 'Cancel request',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    final updated = await controller.cancelVisitorParking(request);
    if (!context.mounted) return;
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to cancel' : 'Request cancelled',
      message: updated == null
          ? (controller.errorMessage.value ?? 'Please try again.')
          : 'The visitor parking request was cancelled.',
      isError: updated == null,
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: tokens.border,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return IconButton(
      onPressed: () => Navigator.of(context).pop(),
      tooltip: 'Close',
      icon: Icon(Icons.close_rounded, color: tokens.muted),
    );
  }
}
