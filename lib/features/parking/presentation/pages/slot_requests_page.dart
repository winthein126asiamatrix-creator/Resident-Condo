import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../controllers/parking_controller.dart';
import '../widgets/slot_request_widgets.dart';

/// Full list of additional parking slot requests.
///
/// A thin host around [SlotRequestsList]: the same cards and details sheet the
/// overview preview uses, with no second list implementation.
class SlotRequestsPage extends StatefulWidget {
  const SlotRequestsPage({super.key});

  @override
  State<SlotRequestsPage> createState() => _SlotRequestsPageState();
}

class _SlotRequestsPageState extends State<SlotRequestsPage> {
  final ParkingController controller = Get.find<ParkingController>();

  @override
  void initState() {
    super.initState();
    controller.loadParking();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(title: 'New slot requests'),
      body: Obx(() {
        final requests = controller.slotRequests.toList();
        return RefreshIndicator(
          onRefresh: controller.loadParking,
          child: ListView(
            key: const Key('slot-requests-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: <Widget>[
              if (requests.isEmpty)
                const AppStateMessage(
                  icon: Icons.playlist_add_outlined,
                  title: 'No parking requests yet',
                  message: 'Your additional parking requests will appear here.',
                )
              else
                SlotRequestsList(requests: requests),
            ],
          ),
        );
      }),
    );
  }
}
