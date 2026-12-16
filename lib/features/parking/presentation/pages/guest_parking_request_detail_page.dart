import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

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
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../widgets/guest_parking_reservation_widgets.dart';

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
    controller.loadGuestParkingRequestDetails(widget.requestId);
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
          onRefresh: () => controller.loadGuestParkingRequestDetails(
            widget.requestId,
            force: true,
          ),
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
              if (_hasPaymentInfo(details)) ...[
                12.h.heightBox(),
                AppSectionCard(
                  title: 'Payment information',
                  child: Column(
                    children: [
                      if (details.computedAmount != null)
                        AppLabelValueRow(
                          label: 'Computed amount',
                          value: _amount(details.computedAmount!),
                        ),
                      if (details.amountPaid != null)
                        AppLabelValueRow(
                          label: 'Amount paid',
                          value: _amount(details.amountPaid!),
                        ),
                      AppLabelValueRow(
                        label: 'Balance',
                        // Null means the invoice is not posted yet: never 0.
                        value: details.balance == null
                            ? 'Not posted yet'
                            : _amount(details.balance!),
                        emphasize: details.balance != null,
                      ),
                    ],
                  ),
                ),
              ],
              if (_hasPass(details)) ...[
                16.h.heightBox(),
                AppPrimaryAction(
                  key: const Key('guest-request-pass'),
                  label: 'View parking pass',
                  icon: Icons.confirmation_number_outlined,
                  onPressed: () => _openPass(details.passUrl!),
                ),
              ],
              if (details.canCancel) ...[
                12.h.heightBox(),
                AppOutlinedButton(
                  key: const Key('guest-request-cancel'),
                  onPressed: () => showGuestParkingRequestCancellation(context),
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

  bool _hasPaymentInfo(GuestParkingRequestDetails details) =>
      details.computedAmount != null ||
      details.amountPaid != null ||
      details.balance != null;

  bool _hasPass(GuestParkingRequestDetails details) =>
      (details.passUrl ?? '').trim().isNotEmpty;

  /// Amounts are shown without a currency symbol: the API does not return a
  /// currency, and one must not be invented.
  String _amount(double value) => AppFormatters.money(value, '');

  String _durationLabel(GuestParkingRequestDetails details) {
    if (details.durationHours != null) return '${details.durationHours} h';
    final from = details.visitFrom;
    final to = details.visitTo;
    if (from == null || to == null) return '–';
    return formatParkingDuration(to.difference(from));
  }

  Future<void> _openPass(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      showAppFeedback(
        context,
        title: 'Parking pass',
        message: 'This parking pass link is not valid.',
        isError: true,
      );
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showAppFeedback(
          context,
          title: 'Parking pass',
          message: 'Unable to open the parking pass. Please try again.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAppFeedback(
        context,
        title: 'Parking pass',
        message: 'Unable to open the parking pass. Please try again.',
        isError: true,
      );
    }
  }
}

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
