import 'dart:async';

import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/guest_parking_display_status.dart';
import '../../domain/entities/guest_parking_request.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../widgets/guest_parking_reservation_widgets.dart';

/// Full details of one guest parking request from
/// `GET /parking/requests/{id}`.
///
/// The request is always re-fetched by id, so another resident's request can
/// never be shown from a list entry.
class GuestParkingRequestDetailPage extends StatefulWidget {
  const GuestParkingRequestDetailPage({
    required this.requestId,
    this.now,
    super.key,
  });

  final int requestId;

  /// Injectable clock for deterministic status/boundary tests.
  final DateTime Function()? now;

  @override
  State<GuestParkingRequestDetailPage> createState() =>
      _GuestParkingRequestDetailPageState();
}

class _GuestParkingRequestDetailPageState
    extends State<GuestParkingRequestDetailPage>
    with WidgetsBindingObserver {
  final ParkingController controller = Get.find<ParkingController>();
  Timer? _boundaryTimer;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(force: true);
  }

  @override
  void dispose() {
    _boundaryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _load(force: true);
  }

  Future<void> _load({bool force = false}) async {
    await controller.loadGuestParkingRequestDetails(
      widget.requestId,
      force: force,
    );
    _scheduleBoundary();
  }

  /// One-shot rebuild at the expected departure, so Overdue/Expired appears
  /// without polling while the page stays open.
  void _scheduleBoundary() {
    _boundaryTimer?.cancel();
    _boundaryTimer = null;
    final details = controller.guestParkingRequestDetails.value;
    final departure = details?.visitTo;
    if (departure == null) return;
    if (details?.checkOut != null) return;
    final delay = departure.toUtc().difference(_now.toUtc());
    if (delay <= Duration.zero) return;
    _boundaryTimer = Timer(delay, () {
      if (mounted) setState(() {});
    });
  }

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
          onRefresh: () => _load(force: true),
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
              _RequestHeader(details: details, now: _now),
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
                      value: details.slot.trim().isEmpty
                          ? 'Not assigned'
                          : details.slot,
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
              if (details.canCancel && details.isLocallyCancellable) ...[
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

  Future<void> _confirmCancelRequest(
    BuildContext context,
    GuestParkingRequestDetails details,
  ) async {
    var reason = '';
    await showAppFormDialog(
      context,
      title: 'Cancel parking request?',
      message: 'The request for ${details.plateNumber} will be cancelled.',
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
          details.id,
          reason: trimmed.isEmpty ? null : trimmed,
        );
        if (updated != null) return AppConfirmResult.success();
        return AppConfirmResult.failure(
          controller.requestCancelError.value ?? 'Unable to cancel.',
        );
      },
    );
  }
}

/// One selectable visitor slot.
class _RequestHeader extends StatelessWidget {
  const _RequestHeader({required this.details, required this.now});

  final GuestParkingRequestDetails details;
  final DateTime now;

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
                  fontWeight: FontWeight.w600,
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
        GuestParkingRequestStatusPill(
          status: GuestParkingDisplayStatus.resolve(details, now: now),
        ),
      ],
    );
  }
}
