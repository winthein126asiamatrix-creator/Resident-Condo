import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../controllers/parking_controller.dart';
import '../widgets/parking_widgets.dart';
import '../widgets/slot_request_widgets.dart';

/// Parking overview.
///
/// Restores the pre-phase2 single-scroll layout (summary, assigned slots,
/// sectioned request previews) on top of the current data model. Each request
/// preview is capped at three items and hidden entirely when its list is
/// empty.
///
/// The two request types stay separate:
/// * New Slot Requests are additional parking requests and keep their
///   management approval workflow.
/// * Guest Vehicle Requests are visitor parking reservations. Their current
///   request/approval/cancellation flow is preserved here; the agreed future
///   flow (instant availability-based reservation with admin check-in/out) is
///   documented on the domain model and must never be mixed into the slot
///   approval workflow.
class ParkingPage extends GetView<ParkingController> {
  const ParkingPage({super.key});

  Future<void> _openSlotRequestSheet(BuildContext context) async {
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

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Parking',
        subtitle: 'Manage your parking and guest access.',
        actions: <Widget>[
          IconButton(
            onPressed: controller.loadParking,
            tooltip: 'Refresh parking',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        // Read every reactive source here: Obx only tracks Rx reads made while
        // its own builder runs, not ones inside child widget builds.
        final slots = controller.slots.toList();
        final vehicles = controller.vehicles.toList();
        final requests = controller.requests.toList();
        final slotRequests = controller.slotRequests.toList();
        final empty =
            slots.isEmpty &&
            vehicles.isEmpty &&
            requests.isEmpty &&
            slotRequests.isEmpty;
        if (controller.isLoading.value && empty) {
          return const Center(child: CircularProgressIndicator());
        }
        final error = controller.errorMessage.value;
        if (error != null && empty) {
          return AppStateMessage(
            title: 'Unable to load parking',
            message: error,
            icon: Icons.local_parking_outlined,
            actionLabel: 'Try again',
            onAction: controller.loadParking,
          );
        }

        final recentSlotRequests = controller.recentSlotRequests;
        final recentVisitorRequests = controller.recentVisitorRequests;

        return RefreshIndicator(
          onRefresh: controller.loadParking,
          child: ListView(
            key: const Key('parking-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              32,
            ),
            children: <Widget>[
              ParkingEntitlementCard(
                entitledSlots: controller.entitledSlotCount,
                assignedSlots: slots.length,
                approvedExtraSlots: controller.approvedExtraSlots,
                residentName: controller.residentName,
                unitLabel: controller.unitLabel,
                onNewSlotRequest: () => _openSlotRequestSheet(context),
              ),
              12.h.heightBox(),
              for (final slot in slots) ...<Widget>[
                ParkingSlotCard(slot: slot),
                10.h.heightBox(),
              ],
              if (slots.isEmpty) ...<Widget>[
                const AppStateMessage(
                  icon: Icons.local_parking_outlined,
                  title: 'No assigned parking slots',
                  message: 'Contact management to request a parking slot.',
                ),
                12.h.heightBox(),
              ],
              8.h.heightBox(),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: tokens.brandTint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.people_alt_outlined,
                            color: tokens.brand,
                            size: 24,
                          ),
                        ),
                        12.w.widthBox(),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Expecting a guest?',
                                style: TextStyle(
                                  color: tokens.ink,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              4.h.heightBox(),
                              Text(
                                "Register your guest's vehicle for a "
                                'time-based parking request. Management will '
                                'approve and assign a slot.',
                                style: TextStyle(
                                  color: tokens.muted,
                                  fontSize: 12.sp,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    14.h.heightBox(),
                    AppPrimaryAction(
                      label: 'Register Guest',
                      icon: Icons.add_rounded,
                      onPressed: () => Get.toNamed(AppRoutes.visitorParking),
                    ),
                  ],
                ),
              ),
              18.h.heightBox(),
              if (slotRequests.isNotEmpty)
                Column(
                  key: const Key('slot-requests-section'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppSectionHeader(
                      title: 'New slot requests',
                      count: slotRequests.length,
                      actionLabel: 'View all',
                      onAction: () =>
                          Get.toNamed(AppRoutes.parkingSlotRequests),
                    ),
                    10.h.heightBox(),
                    SlotRequestsList(requests: recentSlotRequests),
                    18.h.heightBox(),
                  ],
                ),
              if (requests.isNotEmpty)
                Column(
                  key: const Key('guest-requests-section'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppSectionHeader(
                      title: 'Guest vehicle requests',
                      count: requests.length,
                      actionLabel: 'View all',
                      onAction: () =>
                          Get.toNamed(AppRoutes.parkingGuestRequests),
                    ),
                    10.h.heightBox(),
                    VisitorRequestsList(
                      controller: controller,
                      requests: recentVisitorRequests,
                      selectedFilter: controller.requestFilter.value,
                      showFilters: false,
                    ),
                  ],
                ),
            ],
          ),
        );
      }),
    );
  }
}
