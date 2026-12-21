import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../controllers/parking_visitor_controller.dart';
import '../widgets/visitor_record_card.dart';

/// Paginated list of the unit's visitor records (`GET /parking/visitors`).
///
/// Rows carry the **Visitor ID** used by the visitor detail, cancel and pass
/// endpoints - never the parking Request ID.
class VisitorListPage extends StatefulWidget {
  const VisitorListPage({super.key});

  @override
  State<VisitorListPage> createState() => _VisitorListPageState();
}

class _VisitorListPageState extends State<VisitorListPage> {
  final ParkingVisitorController controller = Get.find<ParkingVisitorController>();

  @override
  void initState() {
    super.initState();
    controller.loadVisitors();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Guest parking visitors',
        subtitle: 'Visitors registered for parking',
        actions: [
          IconButton(
            onPressed: controller.loadVisitors,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        final visitors = controller.visitors;
        if (controller.isVisitorsLoading.value && visitors.isEmpty) {
          return const Center(child: CircularProgressIndicator());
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
        if (visitors.isEmpty) {
          return const AppStateMessage(
            title: 'No visitors',
            message: 'Visitor records for your unit will appear here.',
            icon: Icons.people_outline_rounded,
          );
        }
        return RefreshIndicator(
          onRefresh: controller.loadVisitors,
          child: ListView(
            key: const Key('parking-visitors-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              for (final visitor in visitors)
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: VisitorRecordCard(
                    visitor: visitor,
                    onTap: visitor.id == null
                        ? null
                        : () => Get.toNamed(
                            AppRoutes.parkingVisitorDetail,
                            arguments: visitor.id,
                          ),
                  ),
                ),
              if (controller.hasMoreVisitors) ...[
                12.h.heightBox(),
                Center(
                  child: controller.isVisitorsLoadingMore.value
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          key: const Key('parking-visitors-load-more'),
                          onPressed: controller.loadMoreVisitors,
                          child: const Text('Load more visitors'),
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
