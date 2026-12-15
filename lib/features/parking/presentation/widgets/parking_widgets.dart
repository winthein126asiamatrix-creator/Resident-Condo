import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/core/widgets/app_primary_action.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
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

/// Summary of the resident's current parking entitlement.
///
/// Only approved additional requests are folded into the entitled count, so a
/// pending request never looks like extra parking.
class ParkingEntitlementCard extends StatelessWidget {
  const ParkingEntitlementCard({
    required this.entitledSlots,
    required this.assignedSlots,
    required this.approvedExtraSlots,
    required this.residentName,
    required this.unitLabel,
    required this.onNewSlotRequest,
    super.key,
  });

  final int entitledSlots;
  final int assignedSlots;
  final int approvedExtraSlots;
  final String residentName;
  final String unitLabel;

  /// Opens the additional slot request sheet from the Parking page.
  final VoidCallback onNewSlotRequest;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tokens.brandTint,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.local_parking_rounded,
                  color: tokens.brand,
                  size: 26,
                ),
              ),
              12.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Resident Parking',
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    2.h.heightBox(),
                    Text(
                      '$unitLabel · $residentName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                    ),
                  ],
                ),
              ),
              8.w.widthBox(),
              AppStatusPill(
                label: 'Active',
                color: AppPalette.success.withValues(alpha: 0.12),
                textColor: AppPalette.success,
                dense: true,
              ),
            ],
          ),
          14.h.heightBox(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: tokens.brandTint,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Total Entitled Slots',
                        style: TextStyle(
                          color: tokens.mutedStrong,
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      4.h.heightBox(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            '$entitledSlots',
                            key: const Key('parking-entitled-count'),
                            style: TextStyle(
                              color: tokens.brand,
                              fontSize: 30.sp,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                          5.w.widthBox(),
                          Text(
                            entitledSlots == 1 ? 'slot' : 'slots',
                            style: TextStyle(
                              color: tokens.muted,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.confirmation_number_outlined,
                  color: tokens.brand.withValues(alpha: 0.35),
                  size: 30,
                ),
              ],
            ),
          ),
          10.h.heightBox(),
          Row(
            children: <Widget>[
              Text(
                'Parking Type',
                style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
              ),
              10.w.widthBox(),
              Expanded(
                child: Text(
                  ParkingType.assigned.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (approvedExtraSlots > 0) ...<Widget>[
            6.h.heightBox(),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 14,
                  color: AppPalette.success,
                ),
                5.w.widthBox(),
                Expanded(
                  child: Text(
                    '$assignedSlots assigned + $approvedExtraSlots approved '
                    'additional '
                    '${approvedExtraSlots == 1 ? 'slot' : 'slots'}',
                    style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                  ),
                ),
              ],
            ),
          ],
          16.h.heightBox(),
          AppPrimaryAction(
            key: const Key('new-slot-request-button'),
            label: 'New Slot Request',
            icon: Icons.add_rounded,
            onPressed: onNewSlotRequest,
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

/// Filter chips plus the guest vehicle requests they match.
///
/// The full page shows every request with [showFilters]; the overview preview
/// passes the three most recent with filters hidden. Cards, status pills and
/// the details sheet are the same widgets in both places, and the current
/// request/approval/cancellation flow is untouched.
class VisitorRequestsList extends StatelessWidget {
  const VisitorRequestsList({
    required this.controller,
    required this.requests,
    required this.selectedFilter,
    this.showFilters = true,
    super.key,
  });

  final ParkingController controller;
  final List<VisitorParkingRequest> requests;

  /// Passed in rather than read here so the hosting `Obx` tracks the change.
  final ParkingRequestFilter selectedFilter;
  final bool showFilters;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final selected = selectedFilter;
    final visible = showFilters
        ? requests.where((request) => selected.matches(request.status)).toList()
        : requests;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showFilters) ...<Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final filter in ParkingRequestFilter.values)
                ChoiceChip(
                  key: Key('parking-filter-${filter.name}'),
                  label: Text(filter.label),
                  selected: selected == filter,
                  showCheckmark: false,
                  onSelected: (_) => controller.selectRequestFilter(filter),
                  selectedColor: tokens.brand,
                  backgroundColor: tokens.surface,
                  side: BorderSide(
                    color: selected == filter ? tokens.brand : tokens.border,
                  ),
                  shape: const StadiumBorder(),
                  labelStyle: TextStyle(
                    color: selected == filter
                        ? tokens.brandOnDark
                        : tokens.mutedStrong,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          12.h.heightBox(),
        ],
        if (visible.isEmpty)
          AppStateMessage(
            icon: Icons.receipt_long_outlined,
            title: 'No ${selected.label.toLowerCase()} requests',
            message: 'Your guest parking requests will appear here.',
          )
        else
          for (var index = 0; index < visible.length; index++) ...<Widget>[
            if (index > 0) 10.h.heightBox(),
            VisitorRequestCard(
              request: visible[index],
              onTap: () => showVisitorRequestDetailsSheet(
                context,
                controller: controller,
                requestId: visible[index].id,
              ),
            ),
          ],
      ],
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
          title: 'Guest',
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
          : 'The guest parking request was cancelled.',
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
