import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/parking.dart';
import '../controllers/parking_controller.dart';
import '../widgets/parking_widgets.dart';

class ParkingPage extends GetView<ParkingController> {
  const ParkingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Parking',
        subtitle: 'Manage your parking and visitor access.',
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
        final filter = controller.requestFilter.value;
        final section = controller.selectedSection.value;
        final empty = slots.isEmpty && vehicles.isEmpty && requests.isEmpty;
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
              _ParkingSectionTabs(
                selected: section,
                onSelected: controller.selectSection,
              ),
              16.h.heightBox(),
              switch (section) {
                ParkingSection.myParking => _MyParkingTab(
                  controller: controller,
                  slots: slots,
                ),
                ParkingSection.myVehicles => _MyVehiclesTab(
                  controller: controller,
                  vehicles: vehicles,
                ),
                ParkingSection.visitor => _VisitorTab(
                  controller: controller,
                  requests: requests,
                ),
                ParkingSection.requests => _RequestsTab(
                  controller: controller,
                  requests: requests,
                  filter: filter,
                ),
              },
            ],
          ),
        );
      }),
    );
  }
}

String _sectionTabKey(ParkingSection section) => switch (section) {
  ParkingSection.myParking => 'my-parking',
  ParkingSection.myVehicles => 'my-vehicles',
  ParkingSection.visitor => 'visitor',
  ParkingSection.requests => 'requests',
};

/// Icon + label tab strip with an animated underline under the active tab.
class _ParkingSectionTabs extends StatelessWidget {
  const _ParkingSectionTabs({required this.selected, required this.onSelected});

  final ParkingSection selected;
  final ValueChanged<ParkingSection> onSelected;

  static IconData _iconFor(ParkingSection section) => switch (section) {
    ParkingSection.myParking => Icons.directions_car_filled_rounded,
    ParkingSection.myVehicles => Icons.directions_car_outlined,
    ParkingSection.visitor => Icons.people_alt_outlined,
    ParkingSection.requests => Icons.assignment_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / ParkingSection.values.length;
          final underlineWidth = tabWidth * 0.42;
          return Stack(
            children: <Widget>[
              Row(
                children: <Widget>[
                  for (final section in ParkingSection.values)
                    Expanded(
                      child: _ParkingSectionTab(
                        key: Key(
                          'parking-section-tab-${_sectionTabKey(section)}',
                        ),
                        icon: _iconFor(section),
                        label: section.label,
                        selected: section == selected,
                        onTap: () => onSelected(section),
                      ),
                    ),
                ],
              ),
              AnimatedPositioned(
                key: const Key('parking-section-underline'),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left:
                    selected.index * tabWidth + (tabWidth - underlineWidth) / 2,
                bottom: 0,
                child: Container(
                  width: underlineWidth,
                  height: 2,
                  decoration: BoxDecoration(
                    color: tokens.brand,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ParkingSectionTab extends StatelessWidget {
  const _ParkingSectionTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final color = selected ? tokens.brand : tokens.muted;
    return GestureDetector(
      onTap: () {
        vibrateNow();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            4.h.heightBox(),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 11.sp,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyParkingTab extends StatelessWidget {
  const _MyParkingTab({required this.controller, required this.slots});

  final ParkingController controller;
  final List<ParkingSlot> slots;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppCard(
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Assigned slots',
                      style: TextStyle(color: tokens.muted, fontSize: 12.5.sp),
                    ),
                    4.h.heightBox(),
                    Text(
                      '${slots.length}',
                      style: TextStyle(
                        color: tokens.brand,
                        fontSize: 30.sp,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    controller.residentName,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  2.h.heightBox(),
                  Text(
                    controller.unitLabel,
                    style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                  ),
                ],
              ),
            ],
          ),
        ),
        12.h.heightBox(),
        for (final slot in slots) ...<Widget>[
          ParkingSlotCard(slot: slot),
          10.h.heightBox(),
        ],
        if (slots.isEmpty) ...<Widget>[
          const ParkingEmptyState(
            icon: Icons.local_parking_outlined,
            title: 'No assigned parking slots',
            message: 'Contact management to request a parking slot.',
          ),
          12.h.heightBox(),
        ],
      ],
    );
  }
}

class _MyVehiclesTab extends StatelessWidget {
  const _MyVehiclesTab({required this.controller, required this.vehicles});

  final ParkingController controller;
  final List<ResidentVehicle> vehicles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final vehicle in vehicles) ...<Widget>[
          ResidentVehicleCard(
            vehicle: vehicle,
            onTap: () => showVehicleDetailsSheet(
              context,
              vehicle: vehicle,
              slots: controller.slots,
              unitLabel: controller.unitLabel,
            ),
          ),
          10.h.heightBox(),
        ],
        if (vehicles.isEmpty) ...<Widget>[
          const ParkingEmptyState(
            icon: Icons.directions_car_outlined,
            title: 'No registered vehicles',
            message:
                'Vehicles are registered by management. Contact them to add '
                'yours.',
          ),
          12.h.heightBox(),
        ],
        const ParkingInfoNote(
          text:
              'Your vehicles are registered by condominium management. '
              'Contact management if you need to update your vehicle '
              'information.',
        ),
      ],
    );
  }
}

class _VisitorTab extends StatelessWidget {
  const _VisitorTab({required this.controller, required this.requests});

  final ParkingController controller;
  final List<VisitorParkingRequest> requests;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final upcoming = requests
        .where(
          (request) => ParkingRequestFilter.upcoming.matches(request.status),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
                          "Register your visitor's vehicle for a time-based "
                          'parking request. Management will approve and assign '
                          'a slot.',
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
                label: 'Register Visitor',
                icon: Icons.add_rounded,
                onPressed: () => Get.toNamed(AppRoutes.visitorParking),
              ),
            ],
          ),
        ),
        16.h.heightBox(),
        AppSectionHeader(title: 'Upcoming visitors', count: upcoming.length),
        8.h.heightBox(),
        if (upcoming.isEmpty)
          const ParkingEmptyState(
            icon: Icons.event_note_outlined,
            title: 'No visitor requests',
            message: 'Register a visitor to get started.',
          )
        else
          for (final request in upcoming) ...<Widget>[
            VisitorRequestCard(
              request: request,
              onTap: () => showVisitorRequestDetailsSheet(
                context,
                controller: controller,
                requestId: request.id,
              ),
            ),
            10.h.heightBox(),
          ],
      ],
    );
  }
}

class _RequestsTab extends StatelessWidget {
  const _RequestsTab({
    required this.controller,
    required this.requests,
    required this.filter,
  });

  final ParkingController controller;
  final List<VisitorParkingRequest> requests;
  final ParkingRequestFilter filter;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final selected = filter;
    final visible = requests
        .where((request) => filter.matches(request.status))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
        if (visible.isEmpty)
          ParkingEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No ${selected.label.toLowerCase()} requests',
            message: 'Your visitor parking requests will appear here.',
          )
        else
          for (final request in visible) ...<Widget>[
            VisitorRequestCard(
              request: request,
              onTap: () => showVisitorRequestDetailsSheet(
                context,
                controller: controller,
                requestId: request.id,
              ),
            ),
            10.h.heightBox(),
          ],
      ],
    );
  }
}
