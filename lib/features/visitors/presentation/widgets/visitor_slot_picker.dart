import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/widgets/parking_slot_picker_field.dart';
import '../controllers/parking_visitor_controller.dart';

/// Mandatory parking-slot field for Visitor registration.
///
/// The slot list opens in the shared searchable bottom sheet; the form only
/// shows the confirmed selection.
class VisitorSlotPicker extends StatelessWidget {
  const VisitorSlotPicker({
    required this.controller,
    required this.enabled,
    super.key,
  });

  final ParkingVisitorController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final source = ParkingSlotPickerSource(
        slots: () => controller.availableSlots,
        isLoading: () => controller.isAvailableSlotsLoading.value,
        isLoadingMore: () => controller.isAvailableSlotsLoadingMore.value,
        error: () => controller.availableSlotsError.value,
        hasMore: () => controller.hasMoreAvailableSlots,
        onRetry: controller.refreshAvailableSlots,
        onLoadMore: controller.loadMoreAvailableSlots,
      );
      return ParkingSlotPickerField(
        source: source,
        selectedSlot: controller.selectedSlot,
        enabled: enabled,
        onConfirmed: controller.selectSlot,
      );
    });
  }
}
