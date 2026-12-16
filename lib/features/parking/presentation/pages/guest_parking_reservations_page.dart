import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_reservation_widgets.dart';

/// Full list of Guest Vehicle Parking reservations.
///
/// This is deliberately a different route from the guest registration form:
/// it only lists and cancels existing reservations.
class GuestParkingReservationsPage extends GetView<ParkingController> {
  const GuestParkingReservationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Guest parking reservations',
        subtitle: 'Confirmed reservations for your visitors',
      ),
      body: Obx(() {
        final reservations = controller.guestParkingReservations;
        if (controller.isLoading.value && reservations.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final error = controller.errorMessage.value;
        if (error != null && reservations.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load guest parking',
            message: error,
            icon: Icons.local_taxi_outlined,
            actionLabel: 'Try again',
            onAction: controller.loadParking,
          );
        }
        if (reservations.isEmpty) {
          return const AppStateMessage(
            title: 'No guest parking reservations',
            message: 'Reservations you make for your guests will appear here.',
            icon: Icons.local_taxi_outlined,
          );
        }
        return RefreshIndicator(
          onRefresh: controller.loadParking,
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
              for (final reservation in reservations)
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: GuestParkingReservationCard(
                    controller: controller,
                    reservation: reservation,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}
