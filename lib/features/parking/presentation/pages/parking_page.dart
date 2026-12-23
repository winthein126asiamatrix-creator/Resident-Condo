import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/my_parking.dart';
import '../../domain/entities/parking_summary.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_reservation_widgets.dart';
import '../widgets/parking_summary_card.dart';
import '../widgets/rental_request_widgets.dart';
import '../widgets/slot_request_widgets.dart';

/// Parking overview for the signed-in resident.
///
/// * My parking spaces and the assigned-space summary come from
///   `GET /parking/my` ([MyParkingResponse]). `free`/`permanent` are never
///   shown as occupancy.
/// * Guest parking (instant reservations) and additional slot requests
///   (management approval) stay separate workflows.
class ParkingPage extends StatefulWidget {
  const ParkingPage({super.key});

  @override
  State<ParkingPage> createState() => _ParkingPageState();
}

class _ParkingPageState extends State<ParkingPage> {
  final ParkingController controller = Get.find<ParkingController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      controller.ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'parking'.tr,
        actions: [
          IconButton(
            onPressed: controller.refreshParkingPage,
            tooltip: 'refresh'.tr,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refreshParkingPage,
        child: ListView(
          key: const Key('parking-scroll'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.pageTop,
            AppSpacing.gutter,
            AppSpacing.pageBottom,
          ),
          children: [
            _ParkingSummarySection(controller: controller),
            16.h.heightBox(),
            _MyParkingSpacesSection(controller: controller),
            16.h.heightBox(),
            _QuickActions(controller: controller),
             _GuestReservationsPreview(controller: controller),
            _RentalRequestsSection(controller: controller),
           
            
            
          ],
        ),
      ),
    );
  }
}

/// Summary card composed from already-loaded controller data.
///
/// The assigned-space metric comes from `GET /parking/my`; slot request and
/// guest reservation metrics keep their existing sources.
class _ParkingSummarySection extends StatelessWidget {
  const _ParkingSummarySection({required this.controller});

  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final parking = controller.myParking.value;
      final isLoading = controller.isMyParkingLoading.value && parking == null;
      return ParkingSummaryCard(
        summary: parking == null
            ? null
            : ParkingSummary.fromSources(
                allocations: parking.allocations,
                slotRequests: controller.slotRequests,
                guestRequests: controller.guestParkingRequests,
                guestRequestsTotal: controller.guestParkingRequestsTotal.value,
              ),
        isLoading: isLoading,
        errorMessage: controller.myParkingError.value,
      );
    });
  }
}

/// The resident's allocated parking spaces, from `GET /parking/my`.
///
/// `free` and `permanent` are never rendered as occupancy: only the slot, its
/// zone and a Permanent / Rented pill are shown.
class _MyParkingSpacesSection extends StatelessWidget {
  const _MyParkingSpacesSection({required this.controller});

  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final parking = controller.myParking.value;
      final error = controller.myParkingError.value;
      final loading = controller.isMyParkingLoading.value && parking == null;
      final allocations = parking?.allocations ?? const <MyParkingAllocation>[];

      final Widget content;
      if (loading) {
        content = const _SectionLoading(
          message: 'Loading your parking spaces…',
        );
      } else if (error != null && parking == null) {
        content = AppStateMessage(
          title: 'Unable to load parking spaces',
          message: error,
          icon: Icons.local_parking_outlined,
          actionLabel: 'Try again',
          // The controller reuses an in-flight request, so retry cannot fire a
          // duplicate parallel call.
          onAction: () => controller.loadMyParking(force: true),
        );
      } else if (allocations.isEmpty) {
        content = const AppStateMessage(
          title: 'No parking space assigned',
          message: 'No parking space is currently assigned to your unit.',
          icon: Icons.local_parking_outlined,
        );
      } else {
        content = Column(
          children: [
            for (final allocation in allocations)
              Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: _AllocationCard(allocation: allocation),
              ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: 'My parking spaces',
            count: allocations.length,
          ),
          10.h.heightBox(),
          content,
        ],
      );
    });
  }
}

class _AllocationCard extends StatelessWidget {
  const _AllocationCard({required this.allocation});

  final MyParkingAllocation allocation;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final zone = allocation.zone;
    final zoneName = zone?.name.trim() ?? '';
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AppIconTile(
            icon: Icons.local_parking_rounded,
            color: tokens.infoTint,
            size: 38,
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  allocation.slot,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.sp,
                  ),
                ),
                if (zoneName.isNotEmpty) ...[
                  3.h.heightBox(),
                  Text(
                    zoneName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.muted, fontSize: 13.sp,fontWeight: .w500),
                  ),
                ],
              ],
            ),
          ),
          8.w.widthBox(),
          AppStatusPill(
            label: allocation.permanent ? 'Permanent' : 'Rented',
            color: allocation.permanent
                ? tokens.brandTint
                : tokens.surfaceMuted,
            dense: true,
          ),
        ],
      ),
    );
  }
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          10.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: tokens.muted, fontSize: 12.sp),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.controller});
  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppOutlinedButton(
            onPressed: () => Get.toNamed(AppRoutes.guestParkingForm),
            label: 'Guest parking',
            // icon: Icons.local_taxi_outlined,
          ),
        ),
        10.w.widthBox(),
        Expanded(
          child: AppOutlinedButton(
            onPressed: () => _requestParking(context),
            label: 'New parking',
            // icon: Icons.add_road_outlined,
          ),
        ),
      ],
    );
  }

  /// Opens the Additional Parking Request sheet.
  ///
  /// Deliberately does not refresh the parking data: this is a separate
  /// approval workflow from the guest parking reservations.
  Future<void> _requestParking(BuildContext context) async {
    final submitted = await showAdditionalSlotRequestSheet(
      context,
      controller: controller,
    );
    if (!submitted || !context.mounted) return;
    showAppFeedback(
      context,
      title: 'Request submitted',
      message: 'Management will review your additional parking slot request.',
      isError: false,
    );
  }
}

/// The resident's monthly rental requests from `GET /parking/rentals`.
///
/// Loading, empty and error states stay inside the section so the rest of the
/// page keeps working, and the previous list is kept on a failed refresh.
class _RentalRequestsSection extends StatelessWidget {
  const _RentalRequestsSection({required this.controller});
  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final requests = controller.rentalRequests;
      final error = controller.rentalRequestsError.value;
      final loading =
          controller.isRentalRequestsLoading.value && requests.isEmpty;

      final Widget content;
      if (loading) {
        content = const _SectionLoading(message: 'Loading rental requests…');
      } else if (error != null && requests.isEmpty) {
        content = AppStateMessage(
          title: 'Unable to load rental requests',
          message: error,
          icon: Icons.key_outlined,
          actionLabel: 'Try again',
          onAction: controller.loadRentalRequests,
        );
      } else if (requests.isEmpty) {
        content = const AppStateMessage(
          title: 'No rental requests yet',
          message: 'Your monthly parking rental requests will appear here.',
          icon: Icons.key_outlined,
        );
      } else {
        content = Column(
          children: <Widget>[
            for (var index = 0; index < requests.length; index++) ...<Widget>[
              if (index > 0) 10.h.heightBox(),
              RentalRequestCard(request: requests[index]),
            ],
          ],
        );
      }

      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          key: const Key('rental-requests-section'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AppSectionHeader(title: 'Monthly rental', count: requests.length,),
            10.h.heightBox(),
            content,
          ],
        ),
      );
    });
  }
}

/// Up to three latest Additional Parking Requests, hidden when there are none.
class _SlotRequestsPreview extends StatelessWidget {
  const _SlotRequestsPreview({required this.controller});
  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final requests = controller.recentSlotRequests;
      if (requests.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: 20),
        child: Column(
          key: const Key('slot-requests-section'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: 'Parking request',
              count: controller.slotRequests.length,
              actionLabel: 'View all',
              onAction: () => Get.toNamed(AppRoutes.parkingSlotRequests),
            ),
            10.h.heightBox(),
            SlotRequestsList(requests: requests),
            18.h.heightBox(),
          ],
        ),
      );
    });
  }
}

/// Up to three latest Guest Vehicle Parking reservations.
///
/// Hidden once the list is loaded and empty; the loading and error states stay
/// inside the section so the rest of the page keeps working.
class _GuestReservationsPreview extends StatelessWidget {
  const _GuestReservationsPreview({required this.controller});
  final ParkingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final requests = controller.recentGuestParkingRequests;
      final error = controller.guestParkingRequestsError.value;
      final loading =
          controller.isGuestParkingRequestsLoading.value && requests.isEmpty;
      if (requests.isEmpty && !loading && error == null) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: EdgeInsets.only(top: 20),
        child: Column(
          key: const Key('guest-reservations-section'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: 'Guest parking',
              count: controller.guestParkingRequestsTotal.value,
              actionLabel: 'View all',
              onAction: () => Get.toNamed(AppRoutes.parkingGuestReservations),
            ),
            10.h.heightBox(),
            if (loading)
              const _SectionLoading(message: 'Loading guest parking…')
            else if (error != null && requests.isEmpty)
              AppStateMessage(
                title: 'Unable to load guest parking',
                message: error,
                icon: Icons.local_taxi_outlined,
                actionLabel: 'Try again',
                onAction: controller.loadGuestParkingRequests,
              )
            else
              for (final request in requests)
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: GuestParkingRequestCard(
                    request: request,
                    onTap: () => Get.toNamed(
                      AppRoutes.parkingGuestReservationDetail,
                      arguments: request.id,
                    ),
                    onCancel: request.canCancel && request.isLocallyCancellable
                        ? () => confirmCancelRequest(context, request)
                        : null,
                  ),
                ),
          ],
        ),
      );
    });
  }
}
