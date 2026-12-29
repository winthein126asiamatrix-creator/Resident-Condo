import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/theme/app_spacing.dart';

import '../../../../core/utils/app_dates.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

import '../../../../core/widgets/app_dialogs.dart';

import '../../../../core/widgets/app_section.dart';

import '../../domain/entities/facility.dart';

import '../../domain/entities/facility_availability.dart';

import '../controllers/facility_controller.dart';

import '../widgets/facility_image.dart';

import '../widgets/reservation_status_badge.dart';

/// Details of a single reservation, refreshed through
/// `GET /facility-reservations/{id}` and cancellable through
/// `POST /facility-reservations/{id}/cancel` when the backend allows it.
///
/// The record passed in is only the starting point: the screen keeps showing
/// it while the detail request runs and if that request fails, then updates
/// from the API response (including the merged cancellation result).
class ReservationDetailPage extends StatefulWidget {
  const ReservationDetailPage({required this.reservation, super.key});

  final FacilityReservation reservation;

  @override
  State<ReservationDetailPage> createState() => _ReservationDetailPageState();
}

class _ReservationDetailPageState extends State<ReservationDetailPage> {
  FacilityController? get _controller =>
      Get.isRegistered<FacilityController>() ? Get.find<FacilityController>() : null;

  @override
  void initState() {
    super.initState();
    final controller = _controller;
    if (controller != null && widget.reservation.id.trim().isNotEmpty) {
      controller.loadReservationDetail(widget.reservation.id);
    }
  }

  Future<void> _refresh() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.loadReservationDetail(widget.reservation.id);
  }

  FacilityReservation _current(FacilityController? controller) =>
      controller?.reservationById(widget.reservation.id) ?? widget.reservation;

  Future<void> _cancel(FacilityReservation current) async {
    final controller = _controller;
    if (controller == null || controller.isCancelling.value) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel reservation?',
      message:
          'You are about to cancel the reservation for '
          '${current.facilityName} on ${current.date}. '
          'The slot will be released and this cannot be undone.',
      confirmLabel: 'Cancel reservation',
      cancelLabel: 'Keep reservation',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final updated = await controller.cancelReservation(current);
    if (!mounted) return;
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to cancel' : 'Reservation cancelled',
      message: updated == null
          ? (controller.cancelError.value ?? 'Please try again.')
          : 'The reservation has been cancelled.',
      isError: updated == null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    Widget body(FacilityReservation current, Facility? facility) {
      final tokens = AppThemeTokens.of(context);
      final loading = controller?.isReservationDetailLoading.value ?? false;
      final error = controller?.reservationDetailError.value;
      final cancelling = controller?.isCancelling.value ?? false;
      return ListView(
        key: const Key('reservation-detail-scroll'),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.pageTop,
          AppSpacing.gutter,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (loading) ...[
            const LinearProgressIndicator(
              key: Key('reservation-detail-loading'),
              minHeight: 2,
            ),
            10.h.heightBox(),
          ],
          if (error != null) ...[
            _DetailErrorNotice(message: error, onRetry: _refresh),
            12.h.heightBox(),
          ],
          _FacilityHero(facility: facility, reservation: current),
          18.h.heightBox(),
          AppCard(
            key: const Key('reservation-detail-summary'),
            child: Column(
              children: [
                AppLabelValueRow(
                  label: 'Facility',
                  value: current.facilityName,
                  emphasize: true,
                ),
                AppLabelValueRow(
                  label: 'Date',
                  value: AppDates.formatLong(AppDates.parse(current.date)),
                ),
                AppLabelValueRow(label: 'Time', value: current.time),
                AppLabelValueRow(
                  label: 'Guests',
                  value: '${current.guestCount}',
                ),
                AppLabelValueRow(
                  label: 'Duration',
                  value: current.durationLabel,
                ),
                AppLabelValueRow(
                  label: 'Status',
                  valueWidget: Align(
                    alignment: Alignment.centerRight,
                    child: ReservationStatusBadge(reservation: current),
                  ),
                ),
                if (current.rejectionReason != null)
                  AppLabelValueRow(
                    label: 'Rejection reason',
                    value: current.rejectionReason!,
                  ),
                if (current.cancelledAt != null)
                  AppLabelValueRow(
                    label: 'Cancelled on',
                    value: FacilityInstantLabel.dateTimeLabel(
                      current.cancelledAt,
                      timeZone: current.timezone,
                    ),
                  ),
                if (current.id.isNotEmpty)
                  AppLabelValueRow(
                    label: 'Reservation',
                    value: '#${current.id}',
                  ),
                if (current.createdAt.isNotEmpty)
                  AppLabelValueRow(
                    label: 'Requested on',
                    value: FacilityInstantLabel.dateTimeLabel(
                      current.createdAt,
                      timeZone: current.timezone,
                    ),
                  ),
                if (current.reference != null)
                  AppLabelValueRow(
                    label: 'Reference',
                    value: current.reference!,
                  ),
              ],
            ),
          ),
          if (current.canCancel || facility != null) ...[
            18.h.heightBox(),
            if (facility != null)
              AppSectionCard(
                title: 'Good to know',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppLabelValueRow(
                      label: 'Location',
                      value: facility.location,
                    ),
                    if (facility.openingHoursDisplay.isNotEmpty)
                      AppLabelValueRow(
                        label: 'Opening hours',
                        value: facility.openingHoursDisplay,
                      ),
                    AppLabelValueRow(
                      label: 'Capacity',
                      value: facility.capacityLabel,
                    ),
                  ],
                ),
              ),
          ],
          if (current.canCancel) ...[
            20.h.heightBox(),
            FilledButton.icon(
              key: const Key('reservation-detail-cancel'),
              onPressed: cancelling || loading ? null : () => _cancel(current),
              icon: cancelling
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppPalette.danger,
                        ),
                      ),
                    )
                  : const Icon(Icons.cancel_outlined, size: 18),
              label: Text(
                cancelling ? 'Cancelling reservation...' : 'Cancel reservation',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.surface,
                foregroundColor: AppPalette.danger,
                side: BorderSide(color: AppPalette.danger.withValues(alpha: 0.4)),
                minimumSize: Size.fromHeight(50),
              ),
            ),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Reservation Details',
        subtitle: 'Everything you booked',
        onBack: () => Get.back<void>(),
      ),
      body: controller == null
          ? body(widget.reservation, null)
          : Obx(() {
              final current = _current(controller);
              return body(current, controller.facilityById(current.facilityId));
            }),
    );
  }
}

class _DetailErrorNotice extends StatelessWidget {
  const _DetailErrorNotice({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('reservation-detail-error'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppPalette.danger,
          ),
          8.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppPalette.danger,
                fontSize: 14.sp,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          8.w.widthBox(),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.danger,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _FacilityHero extends StatelessWidget {
  const _FacilityHero({required this.reservation, this.facility});

  final FacilityReservation reservation;
  final Facility? facility;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final imageUrl = reservation.facilityImageUrl ?? facility?.imageUrl;
    return Container(
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(20.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 150,
            width: double.infinity,
            child: FacilityImage(imageUrl: imageUrl, fallbackIconSize: 48),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 15, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    reservation.facilityName,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                10.w.widthBox(),
                ReservationStatusBadge(reservation: reservation),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
