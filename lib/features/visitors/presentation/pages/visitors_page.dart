import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../../../core/widgets/branded_loading_view.dart';
import '../controllers/parking_visitor_controller.dart';
import '../widgets/visitor_record_card.dart';
import '../widgets/visitor_summary_card.dart';

/// Resident Visitor hub backed by `GET /parking/visitors`.
///
/// Rows carry the **Visitor ID** used by the detail, pass and cancel
/// endpoints - never the parking Request ID.
class VisitorsPage extends StatefulWidget {
  const VisitorsPage({super.key});

  @override
  State<VisitorsPage> createState() => _VisitorsPageState();
}

class _VisitorsPageState extends State<VisitorsPage> {
  final ParkingVisitorController controller =
      Get.find<ParkingVisitorController>();

  @override
  void initState() {
    super.initState();
    controller.loadVisitors();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Visitors',
        actions: [
          IconButton(
            key: const Key('visitors-appbar-refresh'),
            onPressed: controller.loadVisitors,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        final visitors = controller.visitors;
        if (controller.isVisitorsLoading.value && visitors.isEmpty) {
          return const BrandedLoadingView(message: 'Loading visitors…');
        }
        final error = controller.visitorsError.value;
        if (error != null && visitors.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load visitors',
            message: error,
            icon: Icons.people_outline_rounded,
            actionLabel: 'Try again',
            onAction: controller.loadVisitors,
          );
        }
        return RefreshIndicator(
          onRefresh: controller.loadVisitors,
          child: ListView(
            key: const Key('visitors-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              VisitorSummaryCard(
                totalVisitors: controller.totalVisitors,
                upcomingVisits: controller.upcomingVisits,
                loadedVisitors: visitors.length,
                onRefresh: controller.loadVisitors,
              ),
              16.h.heightBox(),
              AppPrimaryAction(
                key: const Key('register-visitor'),
                label: 'Register visitor',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () => Get.toNamed(AppRoutes.visitorRegister),
              ),
              20.h.heightBox(),
              AppSectionHeader(
                title: 'Recent visitors',
                count: controller.totalVisitors,
              ),
              10.h.heightBox(),
              if (visitors.isEmpty)
                const AppStateMessage(
                  title: 'No visitors yet',
                  message: 'Register a visitor to see their visit here.',
                  icon: Icons.person_add_alt_1_outlined,
                )
              else
                for (final visitor in visitors)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: VisitorRecordCard(
                      visitor: visitor,
                      onTap: visitor.id == null
                          ? null
                          : () => Get.toNamed(
                              AppRoutes.visitorDetail,
                              arguments: visitor.id,
                            ),
                    ),
                  ),
              if (controller.hasMoreVisitors) ...[
                6.h.heightBox(),
                Center(
                  child: controller.isVisitorsLoadingMore.value
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          key: const Key('visitors-load-more'),
                          onPressed: controller.loadMoreVisitors,
                          child: Text(
                            'Load more visitors '
                            '(${visitors.length} of ${controller.totalVisitors})',
                          ),
                        ),
                ),
              ],
            ],
          ),
        );
      }),
    );
  }
}
