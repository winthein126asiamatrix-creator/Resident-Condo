import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../controllers/parking_controller.dart';
import '../widgets/parking_widgets.dart';

/// Full list of guest vehicle parking requests.
///
/// A thin host around [VisitorRequestsList]: the existing filter chips, cards,
/// status pills, details sheet and cancellation flow are reused unchanged.
class VisitorRequestsPage extends GetView<ParkingController> {
  const VisitorRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(title: 'Guest vehicle requests'),
      body: Obx(() {
        final requests = controller.requests.toList();
        return RefreshIndicator(
          onRefresh: controller.loadParking,
          child: ListView(
            key: const Key('visitor-requests-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: <Widget>[
              VisitorRequestsList(
                controller: controller,
                requests: requests,
                selectedFilter: controller.requestFilter.value,
              ),
            ],
          ),
        );
      }),
    );
  }
}
