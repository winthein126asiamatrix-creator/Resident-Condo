import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/parking_slot_tile.dart';
import '../controllers/parking_visitor_controller.dart';

/// Mandatory parking-slot section of the Visitor registration form.
///
/// Reuses the shared slot tile but keeps the Visitor-specific rules here:
/// selecting a slot is required with a vehicle, and a gone slot is never kept.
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
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final slots = controller.availableSlots;
      final loading = controller.isAvailableSlotsLoading.value;
      final error = controller.availableSlotsError.value;
      final selected = controller.selectedSlotId.value;

      Widget content;
      if (loading && slots.isEmpty) {
        content = AppCard(
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              10.w.widthBox(),
              Expanded(
                child: Text(
                  'Checking available slots…',
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              ),
            ],
          ),
        );
      } else if (error != null && slots.isEmpty) {
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              error,
              key: const Key('visitor-slots-error'),
              style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
            ),
            4.h.heightBox(),
            TextButton(
              key: const Key('visitor-slots-retry'),
              onPressed: enabled ? controller.refreshAvailableSlots : null,
              child: const Text('Try again'),
            ),
          ],
        );
      } else if (slots.isEmpty) {
        content = Text(
          'No visitor slots are free for this schedule.',
          key: const Key('visitor-slots-empty'),
          style: TextStyle(color: tokens.muted, fontSize: 12.sp),
        );
      } else {
        content = Column(
          children: [
            if (error != null) ...[
              Text(
                error,
                style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
              ),
              8.h.heightBox(),
            ],
            for (final slot in slots)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: ParkingSlotTile(
                  key: Key('visitor-slot-${slot.id}'),
                  slot: slot,
                  selected: selected == slot.id,
                  onTap: enabled
                      ? () => controller.selectSlot(
                          selected == slot.id ? null : slot.id,
                        )
                      : null,
                ),
              ),
            if (controller.hasMoreAvailableSlots)
              TextButton(
                key: const Key('visitor-slots-load-more'),
                onPressed: enabled && !loading
                    ? controller.loadMoreAvailableSlots
                    : null,
                child: const Text('Load more slots'),
              ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_parking_rounded,
                size: 18,
                color: tokens.brand,
              ),
              8.w.widthBox(),
              Expanded(
                child: Text(
                  'Parking slot',
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                'Required',
                style: TextStyle(
                  color: tokens.brand,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          4.h.heightBox(),
          Text(
            'Choose a free slot for the full visit window.',
            style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
          ),
          10.h.heightBox(),
          content,
        ],
      );
    });
  }
}
