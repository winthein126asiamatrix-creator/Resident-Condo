import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../../domain/entities/parking_slot.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../widgets/guest_parking_reservation_widgets.dart';
import '../widgets/parking_slot_tile.dart';

/// Full details of one guest parking request from
/// `GET /parking/requests/{id}`.
///
/// The request is always re-fetched by id, so another resident's request can
/// never be shown from a list entry.
class GuestParkingRequestDetailPage extends StatefulWidget {
  const GuestParkingRequestDetailPage({required this.requestId, super.key});

  final int requestId;

  @override
  State<GuestParkingRequestDetailPage> createState() =>
      _GuestParkingRequestDetailPageState();
}

class _GuestParkingRequestDetailPageState
    extends State<GuestParkingRequestDetailPage> {
  final ParkingController controller = Get.find<ParkingController>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final details = await controller.loadGuestParkingRequestDetails(
      widget.requestId,
    );
    if (!mounted || details == null) return;
    if (_canChangeSlot(details)) {
      await controller.loadAvailableSlots(SlotQuery.forRequest(details.id));
    }
  }

  /// The backend only lets a slot change before check-in, while the request is
  /// `new` or `allotted`.
  bool _canChangeSlot(GuestParkingRequestDetails details) =>
      details.checkIn == null &&
      (details.stateValue == 'new' || details.stateValue == 'allotted');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Parking request',
        subtitle: 'Request #${widget.requestId}',
      ),
      body: Obx(() {
        final details = controller.guestParkingRequestDetails.value;
        final error = controller.guestParkingRequestDetailsError.value;
        final loading = controller.isGuestParkingRequestDetailsLoading.value;

        if (loading && details == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (error != null && details == null) {
          return AppStateMessage(
            title: 'Unable to load this request',
            message: error,
            icon: Icons.local_taxi_outlined,
            actionLabel: 'Try again',
            onAction: () => controller.loadGuestParkingRequestDetails(
              widget.requestId,
              force: true,
            ),
          );
        }
        if (details == null) {
          return const AppStateMessage(
            title: 'Request unavailable',
            message: 'This parking request could not be found.',
            icon: Icons.local_taxi_outlined,
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            await controller.loadGuestParkingRequestDetails(
              widget.requestId,
              force: true,
            );
            final refreshed = controller.guestParkingRequestDetails.value;
            if (refreshed != null && _canChangeSlot(refreshed)) {
              await controller.loadAvailableSlots(
                SlotQuery.forRequest(refreshed.id),
                force: true,
              );
            }
          },
          child: ListView(
            key: const Key('guest-request-detail-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              _RequestHeader(details: details),
              14.h.heightBox(),
              AppSectionCard(
                title: 'Visitor information',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'Visitor name',
                      value: details.visitorName,
                      emphasize: true,
                    ),
                    AppLabelValueRow(
                      label: 'Host resident',
                      value: details.hostResident,
                    ),
                    AppLabelValueRow(
                      label: 'Host unit',
                      value: details.hostUnit,
                    ),
                    AppLabelValueRow(label: 'Tower', value: details.tower),
                  ],
                ),
              ),
              12.h.heightBox(),
              AppSectionCard(
                title: 'Vehicle information',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'License plate',
                      value: details.plateNumber,
                      emphasize: true,
                    ),
                  ],
                ),
              ),
              12.h.heightBox(),
              AppSectionCard(
                title: 'Parking information',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'Assigned slot',
                      value: details.slot,
                    ),
                    AppLabelValueRow(
                      label: 'Location',
                      value: details.location,
                    ),
                    AppLabelValueRow(label: 'Zone', value: details.zone),
                  ],
                ),
              ),
              12.h.heightBox(),
              AppSectionCard(
                title: 'Parking schedule',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'Expected arrival',
                      value: formatDateTime(details.visitFrom),
                    ),
                    AppLabelValueRow(
                      label: 'Expected departure',
                      value: formatDateTime(details.visitTo),
                    ),
                    AppLabelValueRow(
                      label: 'Actual check-in',
                      value: details.checkIn == null
                          ? 'Not checked in'
                          : formatDateTime(details.checkIn),
                    ),
                    AppLabelValueRow(
                      label: 'Actual check-out',
                      value: details.checkOut == null
                          ? 'Not checked out'
                          : formatDateTime(details.checkOut),
                    ),
                    AppLabelValueRow(
                      label: 'Duration',
                      value: _durationLabel(details),
                    ),
                  ],
                ),
              ),
              if (_canChangeSlot(details)) ...[
                16.h.heightBox(),
                _buildSlotSection(context, details),
              ],
              if (details.canCancel && details.stateValue != 'cancel') ...[
                12.h.heightBox(),
                AppOutlinedButton(
                  key: const Key('guest-request-cancel'),
                  onPressed: controller.isCancellingRequest.value
                      ? null
                      : () => _confirmCancelRequest(context, details),
                  label: 'Cancel request',
                  icon: Icons.cancel_outlined,
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
              ],
            ],
          ),
        );
      }),
    );
  }

  

  String _durationLabel(GuestParkingRequestDetails details) {
    if (details.durationHours != null) return '${details.durationHours} h';
    final from = details.visitFrom;
    final to = details.visitTo;
    if (from == null || to == null) return '–';
    return formatParkingDuration(to.difference(from));
  }

  Widget _buildSlotSection(
    BuildContext context,
    GuestParkingRequestDetails details,
  ) {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final slots = controller.availableSlots;
      final loading = controller.isAvailableSlotsLoading.value;
      final error = controller.availableSlotsError.value;
      final selected = controller.selectedSlotId.value;
      final selectionError = controller.slotSelectionError.value;
      return AppSectionCard(
        title: 'Available slots',
        subtitle: 'Choose a visitor slot for these dates',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (loading && slots.isEmpty)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  10.w.widthBox(),
                  Text(
                    'Loading slots…',
                    style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                  ),
                ],
              )
            else if (error != null && slots.isEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    error,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 12.sp,
                    ),
                  ),
                  6.h.heightBox(),
                  TextButton(
                    onPressed: () => controller.loadAvailableSlots(
                      SlotQuery.forRequest(details.id),
                      force: true,
                    ),
                    child: const Text('Try again'),
                  ),
                ],
              )
            else if (slots.isEmpty)
              Text(
                'No visitor slots are free for this request.',
                style: TextStyle(color: tokens.muted, fontSize: 12.sp),
              )
            else ...[
              for (final slot in slots)
                Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: ParkingSlotTile(
                    slot: slot,
                    selected: slot.id == selected,
                    onTap: () => controller.selectSlot(slot.id),
                  ),
                ),
              if (controller.hasMoreAvailableSlots)
                TextButton(
                  onPressed: loading
                      ? null
                      : controller.loadMoreAvailableSlots,
                  child: const Text('Load more slots'),
                ),
              10.h.heightBox(),
              AppPrimaryAction(
                key: const Key('guest-request-select-slot'),
                label: 'Confirm slot',
                icon: Icons.check_circle_outline_rounded,
                onPressed: selected == null || controller.isSelectingSlot.value
                    ? null
                    : () => _selectSlot(context, details.id, selected),
                isLoading: controller.isSelectingSlot.value,
              ),
            ],
            if (selectionError != null) ...[
              8.h.heightBox(),
              Text(
                selectionError,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12.sp,
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Future<void> _selectSlot(
    BuildContext context,
    int requestId,
    int slotId,
  ) async {
    final updated = await controller.selectParkingSlot(
      slotId: slotId,
      requestId: requestId,
    );
    if (!context.mounted) return;
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to select the slot' : 'Slot selected',
      message: updated == null
          ? (controller.slotSelectionError.value ?? 'Please try again.')
          : 'Your visitor slot is confirmed.',
      isError: updated == null,
    );
  }



  Future<void> _confirmCancelRequest(
    BuildContext context,
    GuestParkingRequestDetails details,
  ) async {
    final reason = TextEditingController();
    try {
      await showAppFormDialog(
        context,
        title: 'Cancel parking request?',
        message: 'The request for ${details.plateNumber} will be cancelled.',
        icon: Icons.cancel_outlined,
        confirmLabel: 'Cancel request',
        pendingLabel: 'Cancelling…',
        child: TextField(
          controller: reason,
          maxLength: 200,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Reason (optional)',
          ),
        ),
        onConfirm: () async {
          final updated = await controller.cancelParkingRequest(
            details.id,
            reason: reason.text.trim().isEmpty ? null : reason.text.trim(),
          );
          if (updated != null) return AppConfirmResult.success();
          return AppConfirmResult.failure(
            controller.requestCancelError.value ?? 'Unable to cancel.',
          );
        },
      );
    } finally {
      reason.dispose();
    }
  }
}

/// One selectable visitor slot.
class _RequestHeader extends StatelessWidget {
  const _RequestHeader({required this.details});

  final GuestParkingRequestDetails details;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                details.visitorName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
              4.h.heightBox(),
              Text(
                details.name,
                style: TextStyle(color: tokens.muted, fontSize: 12.sp),
              ),
            ],
          ),
        ),
        8.w.widthBox(),
        GuestParkingRequestStatusPill(state: details.state),
      ],
    );
  }
}
