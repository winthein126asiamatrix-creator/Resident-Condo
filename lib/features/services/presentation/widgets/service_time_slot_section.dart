import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:test/core/utils/super_print.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/condo_service.dart';
import '../../domain/services/service_scheduling.dart';

/// Morning / Afternoon icons for the period tabs.
IconData serviceTimePeriodIcon(ServiceTimePeriod period) => switch (period) {
  ServiceTimePeriod.morning => Icons.wb_sunny_outlined,
  ServiceTimePeriod.afternoon => Icons.wb_cloudy_outlined,
};

/// Time slot picker shown below the calendar.
///
/// Two period tabs (with per-period available counts) filter a responsive
/// 3-column grid of rounded pill slots. Available slots are white with a
/// subtle border; the selected slot is brand-filled; booked/unavailable slots
/// are muted, struck-through and not selectable. Purely presentational.
class ServiceTimeSlotSection extends StatefulWidget {
  const ServiceTimeSlotSection({
    required this.isLoading,
    required this.error,
    required this.selectedDateLabel,
    required this.allSlots,
    required this.period,
    required this.selectedSlotId,
    required this.onPeriodChanged,
    required this.onSlotSelected,
    required this.onRetry,
    super.key,
  });

  final bool isLoading;
  final String? error;

  /// Selected date shown on the right of the header, e.g. `Dec 1, 2026`.
  final String? selectedDateLabel;

  /// Full slot list for the selected date (available + booked).
  final List<ServiceTimeSlot> allSlots;

  final ServiceTimePeriod period;
  final int? selectedSlotId;
  final ValueChanged<ServiceTimePeriod> onPeriodChanged;
  final ValueChanged<ServiceTimeSlot> onSlotSelected;
  final VoidCallback onRetry;

  @override
  State<ServiceTimeSlotSection> createState() =>
      _ServiceTimeSlotSectionState();
}

class _ServiceTimeSlotSectionState extends State<ServiceTimeSlotSection> {
  /// Unavailable slots are shown by default, preserving the original view.
  bool _showUnavailable = true;

  @override
  Widget build(BuildContext context) {
    final isLoading = widget.isLoading;
    final error = widget.error;
    final selectedDateLabel = widget.selectedDateLabel;
    final allSlots = widget.allSlots;
    final period = widget.period;
    final selectedSlotId = widget.selectedSlotId;
    final onPeriodChanged = widget.onPeriodChanged;
    final onSlotSelected = widget.onSlotSelected;
    final onRetry = widget.onRetry;

    final tokens = AppThemeTokens.of(context);
    final availableCount = ServiceScheduling.availableSlotCount(allSlots);
    // Preserve period/display filters, but never hide the full nine-slot
    // disabled view for a date on which no slot is available.
    final hasAvailableSlot = allSlots.any((slot) => slot.isAvailable);
    final hasUnavailableSlot = allSlots.any((slot) => !slot.isAvailable);
    final periodSlots = hasAvailableSlot
        ? ServiceScheduling.slotsForPeriod(allSlots, period)
        : ServiceScheduling.sortedSlots(allSlots);
    // Filtering is presentation only; the underlying availability data and
    // the selected slot are untouched.
    final visible = _showUnavailable
        ? periodSlots
        : periodSlots.where((slot) => slot.isAvailable).toList();
    final hiddenUnavailable =
        !_showUnavailable &&
        visible.isEmpty &&
        periodSlots.any((slot) => !slot.isAvailable);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: clock + "Time slot" + selected date & available count.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: tokens.brand),
              8.w.widthBox(),
              Text(
                'Time slot',
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  selectedDateLabel == null
                      ? ''
                      : '$selectedDateLabel · $availableCount available',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                ),
              ),
            ],
          ),
          12.h.heightBox(),
          _PeriodTabs(
            period: period,
            allSlots: allSlots,
            onChanged: onPeriodChanged,
          ),
          12.h.heightBox(),
          if (!isLoading &&
              (error == null || error.isEmpty) &&
              hasUnavailableSlot) ...[
            _UnavailableSlotsToggle(
              value: _showUnavailable,
              onChanged: (value) {
                superPrint("Show Unavailable");
                setState(() => _showUnavailable = value);
              },
            ),
            8.h.heightBox(),
          ],
          // Loading state.
          if (isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: tokens.brand,
                  ),
                ),
              ),
            )
          // Error state (does not clear any already-shown availability).
          else if (error != null && error!.isNotEmpty)
            _SlotMessage(
              icon: Icons.error_outline_rounded,
              title: 'Couldn\'t load times',
              message: error!,
              actionLabel: 'Retry',
              onAction: onRetry,
            )
          // Empty state.
          else if (visible.isEmpty)
            _SlotMessage(
              icon: Icons.event_busy_rounded,
              title: allSlots.isEmpty || hiddenUnavailable
                  ? 'No available time slots'
                  : 'No times in this period',
              message: allSlots.isEmpty
                  ? 'No available time slots in the next 120 days. You can choose any today-or-future date, but no slot can be confirmed.'
                  : hiddenUnavailable
                  ? 'Every time on this date is unavailable. Turn on "Show unavailable slots" to see them.'
                  : 'There are no slots in this period for the selected date.',
            )
          else
            _SlotGrid(
              slots: visible,
              selectedSlotId: selectedSlotId,
              onSlotSelected: onSlotSelected,
            ),
          10.h.heightBox(),
        ],
      ),
    );
  }
}

class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({
    required this.period,
    required this.allSlots,
    required this.onChanged,
  });

  final ServiceTimePeriod period;
  final List<ServiceTimeSlot> allSlots;
  final ValueChanged<ServiceTimePeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final value in ServiceTimePeriod.ordered) ...[
          Expanded(
            child: _PeriodTab(
              period: value,
              count: ServiceScheduling.availableCountForPeriod(allSlots, value),
              selected: value == period,
              onTap: () => onChanged(value),
            ),
          ),
          if (value != ServiceTimePeriod.ordered.last) 8.w.widthBox(),
        ],
      ],
    );
  }
}

class _PeriodTab extends StatelessWidget {
  const _PeriodTab({
    required this.period,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final ServiceTimePeriod period;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final accent = selected ? tokens.brand : tokens.mutedStrong;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tokens.brandTint : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: selected ? tokens.brandBorder : tokens.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      serviceTimePeriodIcon(period),
                      size: 17,
                      color: accent,
                    ),
                    6.w.widthBox(),
                    Text(
                      period.label,
                      style: TextStyle(
                        color: accent,
                        fontSize: 12.5.sp,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                    6.w.widthBox(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? tokens.brand.withValues(alpha: 0.14)
                            : tokens.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: accent,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnavailableSlotsToggle extends StatelessWidget {
  const _UnavailableSlotsToggle({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return MergeSemantics(
      child: Row(
        children: [
          Icon(Icons.visibility_off_outlined, size: 15, color: tokens.muted),
          6.w.widthBox(),
          Expanded(
            child: Text(
              'Show unavailable slots',
              style: TextStyle(
                color: tokens.mutedStrong,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Switch.adaptive(
            key: const Key('show-unavailable-slots'),
            value: value,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

class _SlotGrid extends StatelessWidget {
  const _SlotGrid({
    required this.slots,
    required this.selectedSlotId,
    required this.onSlotSelected,
  });

  final List<ServiceTimeSlot> slots;
  final int? selectedSlotId;
  final ValueChanged<ServiceTimeSlot> onSlotSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final available = constraints.maxWidth;
        // Responsive 3-column grid where space allows; collapses on narrow
        // widths.
        final columns = available >= 360
            ? 3
            : available >= 240
            ? 2
            : 1;
        final itemWidth = (available - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final slot in slots)
              SizedBox(
                width: itemWidth,
                child: _SlotButton(
                  slot: slot,
                  selected: slot.id == selectedSlotId,
                  onTap: () => onSlotSelected(slot),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SlotButton extends StatelessWidget {
  const _SlotButton({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final ServiceTimeSlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final booked = ServiceScheduling.slotIsBooked(slot);
    final enabled = slot.isAvailable; // booked/unavailable can't be selected

    final Color textColor;
    if (booked) {
      textColor = tokens.faint;
    } else if (selected) {
      textColor = tokens.onBrand;
    } else {
      textColor = tokens.ink;
    }

    final startLabel = ServiceScheduling.slotLabel(slot);
    final endLabel = ServiceScheduling.slotEndLabel(slot);
    final label = endLabel.isEmpty ? startLabel : '$startLabel – $endLabel';

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '$label${booked ? ', booked' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: booked
              ? tokens.surfaceMuted
              : selected
              ? tokens.brand
              :tokens.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? tokens.brand : tokens.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 12.5.sp,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      // Strikethrough where appropriate for booked/unavailable.
                      decoration: booked ? TextDecoration.lineThrough : null,
                      decorationColor: textColor,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Unavailable slots remain visible and disabled.

class _SlotMessage extends StatelessWidget {
  const _SlotMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: tokens.faint),
            8.h.heightBox(),
            Text(
              title,
              style: TextStyle(
                color: tokens.mutedStrong,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            4.h.heightBox(),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.muted, fontSize: 12.sp),
            ),
            if (actionLabel != null && onAction != null) ...[
              10.h.heightBox(),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: tokens.brand,
                  minimumSize: const Size(AppSpacing.minTouchTarget, 40),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
