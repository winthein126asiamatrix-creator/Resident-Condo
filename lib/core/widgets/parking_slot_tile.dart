import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/visitor_parking_slot.dart';
import '../theme/app_theme_tokens.dart';
import '../utils/sized_box_extensions.dart';
import 'app_card.dart';

/// One selectable visitor slot.
///
/// Shared by the parking request detail and the visitor registration form so
/// the visuals, selected state and tap behavior cannot drift.
class ParkingSlotTile extends StatelessWidget {
  const ParkingSlotTile({
    required this.slot,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ParkingSlot slot;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final location = slot.location?.name ?? '';
    final zone = slot.zone?.name ?? '';
    final meta = [location, zone].where((part) => part.isNotEmpty).join(' · ');
    return AppCard(
      onTap: onTap,
      color: selected ? tokens.brandTint : null,
      borderColor: selected ? tokens.brand : null,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(
            Icons.local_parking_rounded,
            size: 20,
            color: selected ? tokens.brand : tokens.muted,
          ),
          10.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: tokens.ink,
                  ),
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                  ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: tokens.brand, size: 20),
        ],
      ),
    );
  }
}
