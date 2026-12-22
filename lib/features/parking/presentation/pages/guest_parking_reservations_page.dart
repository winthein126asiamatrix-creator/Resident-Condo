import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_reservation_widgets.dart';

/// Full paginated list of Guest Vehicle Parking requests from the backend.
///
/// This is deliberately a different route from the guest registration form:
/// it only lists and opens existing requests.
class GuestParkingReservationsPage extends StatefulWidget {
  const GuestParkingReservationsPage({super.key});

  @override
  State<GuestParkingReservationsPage> createState() =>
      _GuestParkingReservationsPageState();
}

class _GuestParkingReservationsPageState
    extends State<GuestParkingReservationsPage> {
  final ParkingController controller = Get.find<ParkingController>();

  /// Keeps the first frame on the loading state until the post-frame load
  /// starts. Setting Rx state during mounting would mark a listening Obx dirty
  /// mid-build.
  bool _initialLoadPending = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _initialLoadPending = false);
      controller.loadGuestParkingRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Guest parking reservations',
        subtitle: 'Requests for your unit',
        actions: [
          IconButton(
            onPressed: controller.loadGuestParkingRequests,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        final requests = controller.guestParkingRequests;
        final loading = controller.isGuestParkingRequestsLoading.value;
        if (_initialLoadPending || (loading && requests.isEmpty)) {
          return const Center(child: CircularProgressIndicator());
        }
        final error = controller.guestParkingRequestsError.value;
        if (error != null && requests.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load guest parking',
            message: error,
            icon: Icons.local_taxi_outlined,
            actionLabel: 'Try again',
            onAction: controller.loadGuestParkingRequests,
          );
        }
        if (requests.isEmpty) {
          return const AppStateMessage(
            title: 'No guest parking reservations',
            message: 'Reservations you make for your guests will appear here.',
            icon: Icons.local_taxi_outlined,
          );
        }
        return RefreshIndicator(
          onRefresh: controller.loadGuestParkingRequests,
          child: ListView(
            key: const Key('guest-reservations-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              for (final request in requests)
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: GuestParkingRequestCard(
                    request: request,
                    onTap: () => Get.toNamed(
                      AppRoutes.parkingGuestReservationDetail,
                      arguments: request.id,
                    ),
                    onCancel:
                        request.canCancel && request.isLocallyCancellable
                        ? () => confirmCancelRequest(context, request)
                        : null,
                  ),
                ),
              if (controller.hasMoreGuestParkingRequests) ...[
                12.h.heightBox(),
                Center(
                  child: controller.isGuestParkingRequestsLoadingMore.value
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          key: const Key('guest-reservations-load-more'),
                          onPressed: controller.loadMoreGuestParkingRequests,
                          child: const Text('Load more requests'),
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
