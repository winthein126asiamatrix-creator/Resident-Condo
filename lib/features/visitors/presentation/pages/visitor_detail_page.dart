import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking_visitor.dart';
import '../controllers/parking_visitor_controller.dart';
import '../widgets/visitor_record_card.dart';
import '../../../../core/utils/condo_time.dart';

/// One visitor from `GET /parking/visitors/{id}`.
///
/// Every action here uses the **Visitor ID**; the linked parking request is
/// only displayed, never substituted for it.
class VisitorDetailPage extends StatefulWidget {
  const VisitorDetailPage({
    required this.visitorId,
    this.title = 'Guest parking visitor',
    super.key,
  });

  final int visitorId;

  /// Route-specific title: Parking keeps its guest-parking wording while the
  /// Visitors route reads as the resident Visitor detail.
  final String title;

  @override
  State<VisitorDetailPage> createState() =>
      _VisitorDetailPageState();
}

class _VisitorDetailPageState extends State<VisitorDetailPage> {
  final ParkingVisitorController controller = Get.find<ParkingVisitorController>();

  @override
  void initState() {
    super.initState();
    controller.loadVisitorDetails(widget.visitorId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: widget.title,
        subtitle: 'Visitor #${widget.visitorId}',
      ),
      body: Obx(() {
        final visitor = controller.visitorDetails.value;
        final error = controller.visitorDetailError.value;
        final loading = controller.isVisitorDetailLoading.value;

        if (loading && visitor == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (error != null && visitor == null) {
          return AppStateMessage(
            title: 'Unable to load this visitor',
            message: error,
            icon: Icons.people_outline_rounded,
            actionLabel: 'Try again',
            onAction: () =>
                controller.loadVisitorDetails(widget.visitorId, force: true),
          );
        }
        if (visitor == null) {
          return const AppStateMessage(
            title: 'Visitor unavailable',
            message: 'This visitor could not be found.',
            icon: Icons.people_outline_rounded,
          );
        }
        return RefreshIndicator(
          onRefresh: () =>
              controller.loadVisitorDetails(widget.visitorId, force: true),
          child: ListView(
            key: const Key('parking-visitor-detail-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              _VisitorHeader(visitor: visitor),
              14.h.heightBox(),
              AppSectionCard(
                title: 'Visitor information',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'Reference',
                      value: visitor.reference.isEmpty
                          ? '–'
                          : visitor.reference,
                    ),
                    AppLabelValueRow(
                      label: 'Phone',
                      value: (visitor.phone ?? '').isEmpty
                          ? '–'
                          : visitor.phone!,
                    ),
                    AppLabelValueRow(
                      label: 'Host unit',
                      value: visitor.hostUnit.isEmpty ? '–' : visitor.hostUnit,
                    ),
                    AppLabelValueRow(
                      label: 'Arrival',
                      value: formatCondoTimeOrDash(visitor.visitFrom),
                    ),
                    AppLabelValueRow(
                      label: 'Expected departure',
                      value: formatCondoTimeOrDash(visitor.visitTo),
                    ),
                    if ((visitor.note ?? '').isNotEmpty)
                      AppLabelValueRow(label: 'Note', value: visitor.note!),
                  ],
                ),
              ),
              if (visitor.hasVehicle) ...[
                12.h.heightBox(),
                AppSectionCard(
                  title: 'Vehicle information',
                  child: Column(
                    children: [
                      AppLabelValueRow(
                        label: 'License plate',
                        value: (visitor.plateNumber ?? '').isEmpty
                            ? '–'
                            : visitor.plateNumber!,
                        emphasize: true,
                      ),
                      AppLabelValueRow(
                        label: 'Vehicle type',
                        value: (visitor.vehicleType ?? '').isEmpty
                            ? '–'
                            : visitor.vehicleType!,
                      ),
                      AppLabelValueRow(
                        label: 'Brand',
                        value: (visitor.vehicleBrand ?? '').isEmpty
                            ? '–'
                            : visitor.vehicleBrand!,
                      ),
                      AppLabelValueRow(
                        label: 'Model',
                        value: (visitor.vehicleModel ?? '').isEmpty
                            ? '–'
                            : visitor.vehicleModel!,
                      ),
                      AppLabelValueRow(
                        label: 'Colour',
                        value: (visitor.vehicleColor ?? '').isEmpty
                            ? '–'
                            : visitor.vehicleColor!,
                      ),
                    ],
                  ),
                ),
              ],
              if (visitor.parkingRequest != null ||
                  visitor.parkingRequestId != null) ...[
                12.h.heightBox(),
                _ParkingRequestSection(visitor: visitor),
              ],
              16.h.heightBox(),
              _buildActions(context, visitor),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildActions(BuildContext context, VisitorDetail visitor) {
    final id = visitor.id;
    if (id == null) return const SizedBox.shrink();
    final canCancel =
        visitor.canCancel &&
        visitor.stateValue.trim().toLowerCase() != 'cancelled';
    return Obx(() {
      final downloading = controller.isDownloadingVisitorPass.value;
      final cancelling = controller.isCancellingVisitor.value;
      return Column(
        children: [
          AppOutlinedButton(
            key: const Key('visitor-pass-download'),
            onPressed: downloading ? null : () => _downloadPass(context, id),
            label: 'Download visitor pass',
            icon: Icons.picture_as_pdf_outlined,
          ),
          if (canCancel) ...[
            10.h.heightBox(),
            AppOutlinedButton(
              key: const Key('visitor-cancel'),
              onPressed: cancelling ? null : () => _cancel(context, id),
              label: 'Cancel visitor',
              icon: Icons.cancel_outlined,
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
          ],
        ],
      );
    });
  }

  Future<void> _downloadPass(BuildContext context, int visitorId) async {
    final saved = await controller.downloadVisitorPass(visitorId);
    if (!context.mounted) return;
    showAppFeedback(
      context,
      title: saved == null ? 'Unable to download pass' : 'Visitor pass saved',
      message: saved == null
          ? (controller.visitorPassError.value ?? 'Please try again.')
          : 'Saved ${saved.fileName} to ${saved.location}.',
      isError: saved == null,
    );
  }

  Future<void> _cancel(BuildContext context, int visitorId) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancel this visitor?',
      message:
          'The visitor pass will stop working and the linked parking request '
          'will be cancelled.',
      confirmLabel: 'Cancel visitor',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final cancelled = await controller.cancelVisitor(visitorId);
    if (!context.mounted) return;
    showAppFeedback(
      context,
      title: cancelled == null ? 'Unable to cancel' : 'Visitor cancelled',
      message: cancelled == null
          ? (controller.visitorCancelError.value ?? 'Please try again.')
          : 'The visitor and parking request were cancelled.',
      isError: cancelled == null,
    );
  }
}

/// Read-only parking information returned by the Visitor API.
///
/// Prefers the nested `parking_request` object and falls back to the flat
/// summary fields. It never imports or drives the Parking feature.
class _ParkingRequestSection extends StatelessWidget {
  const _ParkingRequestSection({required this.visitor});

  final VisitorDetail visitor;

  @override
  Widget build(BuildContext context) {
    final request = visitor.parkingRequest;
    final id = request?.id ?? visitor.parkingRequestId;
    final state = request?.stateLabel ?? (visitor.parkingState ?? '');
    final slot = (request?.slot ?? '').trim();
    return AppSectionCard(
      title: 'Parking request',
      child: Column(
        children: [
          AppLabelValueRow(
            label: 'Request ID',
            value: id == null ? '–' : '#$id',
          ),
          AppLabelValueRow(
            label: 'State',
            value: state.isEmpty ? '–' : state,
          ),
          AppLabelValueRow(
            label: 'Slot',
            value: slot.isEmpty ? 'Not assigned yet' : slot,
          ),
          if (request != null && request.tower.isNotEmpty)
            AppLabelValueRow(label: 'Tower', value: request.tower),
          if (request != null &&
              (request.visitFrom != null || request.visitTo != null))
            AppLabelValueRow(
              label: 'Visit',
              value:
                  '${formatCondoTimeOrDash(request.visitFrom)} → '
                  '${formatCondoTimeOrDash(request.visitTo)}',
            ),
          if (request?.checkIn != null)
            AppLabelValueRow(
              label: 'Check in',
              value: formatCondoTime(request!.checkIn!),
            ),
          if (request?.checkOut != null)
            AppLabelValueRow(
              label: 'Check out',
              value: formatCondoTime(request!.checkOut!),
            ),
        ],
      ),
    );
  }
}

class _VisitorHeader extends StatelessWidget {
  const _VisitorHeader({required this.visitor});

  final VisitorDetail visitor;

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
                visitor.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (visitor.reference.isNotEmpty) ...[
                4.h.heightBox(),
                Text(
                  visitor.reference,
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              ],
            ],
          ),
        ),
        8.w.widthBox(),
        AppStatusPill(
          label: visitor.stateLabel,
          color: visitorStateColor(context, visitor.stateValue),
          dense: true,
        ),
      ],
    );
  }
}
