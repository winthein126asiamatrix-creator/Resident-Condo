import 'dart:async';

import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_section.dart';

import '../../../../core/widgets/app_status_pill.dart';

import '../../../complaints/presentation/controllers/complaint_controller.dart';

import '../../../config/domain/entities/condo_config.dart';

import '../../../config/presentation/controllers/condo_config_controller.dart';

import '../../../lease/domain/entities/lease.dart';

import '../../../lease/presentation/controllers/lease_controller.dart';

import '../../../parking/presentation/controllers/parking_controller.dart';

import '../../../rules/presentation/controllers/rules_controller.dart';
import '../../../services/presentation/controllers/condo_service_controller.dart';

import '../../../session/presentation/controllers/session_controller.dart';

import '../../../visitors/presentation/controllers/parking_visitor_controller.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

/// Hub for every resident module that is not part of the bottom navigation.
class MoreServicesPage extends StatefulWidget {
  const MoreServicesPage({super.key});

  @override
  State<MoreServicesPage> createState() => _MoreServicesPageState();
}

class _MoreServicesPageState extends State<MoreServicesPage> {
  @override
  void initState() {
    super.initState();
    // Cache-only: keeps the Parking badge without waking the Parking API.
    if (Get.isRegistered<ParkingController>()) {
      unawaited(
        Get.find<ParkingController>().hydrateMyParkingFromCache(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = Get.find<SessionController>();
    final tokens = AppThemeTokens.of(context);
    final config = Get.isRegistered<CondoConfigController>()
        ? Get.find<CondoConfigController>()
        : null;
    bool enabled(CondoFeature feature) =>
        config == null || config.isFeatureEnabled(feature);
    return Scaffold(
      appBar: AppDetailAppBar(title: 'More services'),
      body: SafeArea(
        child: Obx(
          () => ListView(
            key: Key('more-scroll'),
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              AppHeroPanel(
                icon: Icons.grid_view_rounded,
                title: 'Resident services',
                subtitle:
                    'Everything for ${session.session.value?.unitLabel ?? ''}',
                // footnote:
                //     'You are signed in as ${session.session.value?.role.label ?? 'Resident'}. '
                //     'Some screens change with your role.',
              ),
              20.h.heightBox(),
              if (enabled(CondoFeature.lease) ||
                  enabled(CondoFeature.visitors) ||
                  enabled(CondoFeature.parking)) ...[
                AppSectionHeader(title: 'Home & living'),
                10.h.heightBox(),
                if (enabled(CondoFeature.lease))
                  _ModuleTile(
                    route: AppRoutes.lease,
                    icon: Icons.description_rounded,
                    color: tokens.brandTint,
                    title: 'Rental & lease',
                    subtitle: 'Term progress, expiry and renewal',
                    badge: _leaseSubtitle(),
                  ),
                if (enabled(CondoFeature.visitors))
                  _ModuleTile(
                    route: AppRoutes.visitors,
                    icon: Icons.people_alt_rounded,
                    color: tokens.brandTint,
                    title: 'Visitors',
                    subtitle: 'Register visitors, passes and parking',
                    badge: _visitorBadge(),
                  ),
                if (enabled(CondoFeature.parking))
                  _ModuleTile(
                    route: AppRoutes.parking,
                    icon: Icons.directions_car_rounded,
                    color: tokens.brandTint,
                    title: 'Parking',
                    subtitle: 'Your bay, access log and guest parking',
                    badge: _parkingBadge(),
                  ),
                18.h.heightBox(),
              ],
              if (enabled(CondoFeature.convenienceStore) ||
                  enabled(CondoFeature.condoServices) ||
                  enabled(CondoFeature.complaints) ||
                  enabled(CondoFeature.rulesViolations)) ...[
                AppSectionHeader(title: 'Building services'),
                10.h.heightBox(),
                if (enabled(CondoFeature.convenienceStore))
                  _ModuleTile(
                    route: AppRoutes.store,
                    icon: Icons.storefront_rounded,
                    color: tokens.brandTint,
                    title: 'Convenience Store',
                    subtitle: 'Groceries, snacks and drinks to your door',
                  ),
                if (enabled(CondoFeature.condoServices))
                  _ModuleTile(
                    route: AppRoutes.services,
                    icon: Icons.room_service_rounded,
                    color: tokens.brandTint,
                    title: 'Condo services',
                    subtitle: 'Cleaning, laundry, pest control and more',
                    badge: _serviceBadge(),
                  ),
                if (enabled(CondoFeature.complaints))
                  _ModuleTile(
                    route: AppRoutes.complaints,
                    icon: Icons.support_agent_rounded,
                    color: tokens.brandTint,
                    title: 'Complaints',
                    subtitle: 'Report an issue to the community team',
                    badge: _complaintBadge(),
                  ),
                if (enabled(CondoFeature.rulesViolations))
                  _ModuleTile(
                    route: AppRoutes.rules,
                    icon: Icons.gavel_rounded,
                    color: tokens.brandTint,
                    title: 'Rules & violations',
                    subtitle: 'Community rules, fines and appeals',
                    badge: _violationBadge(),
                  ),
                18.h.heightBox(),
              ],
              AppSectionHeader(title: 'Account'),
              10.h.heightBox(),
              _ModuleTile(
                route: AppRoutes.unit,
                icon: Icons.home_work_rounded,
                color: tokens.brandTint,
                title: 'My unit',
                subtitle: 'Owner, tenant, residents and parking details',
              ),
              _ModuleTile(
                route: AppRoutes.announcements,
                icon: Icons.campaign_rounded,
                color: tokens.brandTint,
                title: 'Announcements',
                subtitle: 'Notices from the management team',
              ),
              _ModuleTile(
                route: AppRoutes.notifications,
                icon: Icons.notifications_none_rounded,
                color: tokens.brandTint,
                title: 'Notifications',
                subtitle: 'All your resident updates',
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _leaseSubtitle() {
    if (!Get.isRegistered<LeaseController>()) return null;
    final controller = Get.find<LeaseController>();
    final lease = controller.activeLease;
    if (lease == null) return null;
    return lease.isExpiringSoon
        ? 'Expires in ${lease.daysRemaining} days'
        : lease.status.label;
  }

  String? _visitorBadge() {
    if (!Get.isRegistered<ParkingVisitorController>()) return null;
    final controller = Get.find<ParkingVisitorController>();
    final total = controller.totalVisitors;
    if (total == 0) return null;
    return '$total total';
  }

  String? _parkingBadge() {
    // Same authoritative source as the Parking page's My parking spaces.
    // The parking controller already loads `GET /parking/my` app-wide, so
    // reading it here adds no request.
    if (!Get.isRegistered<ParkingController>()) return null;
    final allocations =
        Get.find<ParkingController>().myParking.value?.allocations;
    if (allocations == null || allocations.isEmpty) return null;
    return 'Slot ${allocations.first.slot}';
  }

  String? _serviceBadge() {
    if (!Get.isRegistered<CondoServiceController>()) return null;
    return '${Get.find<CondoServiceController>().openRequestCount} open';
  }

  String? _complaintBadge() {
    if (!Get.isRegistered<ComplaintController>()) return null;
    return '${Get.find<ComplaintController>().openCount} open';
  }

  String? _violationBadge() {
    if (!Get.isRegistered<RulesController>()) return null;
    return '${Get.find<RulesController>().openViolationCount} open';
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.route,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.badge,
  });

  final String route;
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () {
          vibrateNow();
          Get.toNamed(route);
        },
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            AppIconTile(icon: icon, color: color, size: 42),
            12.w.widthBox(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800)),
                  3.h.heightBox(),
                  Text(
                    subtitle,
                    style: TextStyle(color: tokens.muted, fontSize: 13.sp),
                  ),
                ],
              ),
            ),
            // if (badge != null)
            //   AppStatusPill(label: badge!, color: color, dense: true)
            // else
            //   Icon(Icons.chevron_right_rounded, color: tokens.faint),
          ],
        ),
      ),
    );
  }
}
