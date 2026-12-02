import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/condo_service.dart';
import '../../domain/services/service_scheduling.dart';

/// Monday-first monthly calendar for picking a booking date.
///
/// Purely presentational; all availability and restriction logic is resolved
/// by [ServiceScheduling] and passed in. Real availability data drives the
/// green "has open times" dot, disabled muted styling, Sunday-closed rules and
/// past-date restriction; nothing is hardcoded.
class ServiceDatePicker extends StatelessWidget {
  const ServiceDatePicker({
    required this.service,
    required this.selectedDate,
    required this.visibleMonth,
    required this.closedOnSundays,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDateSelected,
    this.today,
    super.key,
  });

  final CondoService service;
  final DateTime? selectedDate;

  /// Month currently shown (any day in the month; normalized internally).
  final DateTime visibleMonth;

  /// Whether the service is closed on Sundays (disables Sundays + legend).
  final bool closedOnSundays;

  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDateSelected;

  /// Injectable "today" for testing; defaults to the real current date.
  final DateTime? today;

  static const double _cellHeight = 44;
  static const double _dotSize = 5;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final month = ServiceScheduling.firstOfMonth(visibleMonth);
    final days = ServiceScheduling.buildMonthCalendar(
      service,
      month,
      selectedDate: selectedDate,
      now: today,
      closedOnSundays: closedOnSundays,
    );

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: calendar icon + "Date" + month/year + prev/next.
          Text(
            'Schedule',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.sp,
              color: tokens.ink,
            ),
          ),
          4.h.heightBox(),
          Text(
            'Choose a preferred date and time',
            style: TextStyle(color: tokens.muted, fontSize: 12.sp),
          ),
          10.h.heightBox(),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 16, color: tokens.brand),
              8.w.widthBox(),
              Text(
                'Date',
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                ServiceScheduling.formatMonthYear(month),
                style: TextStyle(
                  color: tokens.mutedStrong,
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              4.w.widthBox(),
              _NavButton(
                key: const Key('service-calendar-prev-month'),
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous month',
                onPressed: onPreviousMonth,
              ),
              _NavButton(
                key: const Key('service-calendar-next-month'),
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next month',
                onPressed: onNextMonth,
              ),
            ],
          ),
          12.h.heightBox(),
          // Weekday labels, Monday first.
          Row(
            children: [
              for (final label in ServiceScheduling.weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: tokens.muted,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          6.h.heightBox(),
          // Month grid.
          for (var week = 0; week < days.length / 7; week++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _DayCell(
                      day: days[week * 7 + col],
                      cellHeight: _cellHeight,
                      dotSize: _dotSize,
                      onTap: onDateSelected,
                    ),
                  ),
              ],
            ),
          12.h.heightBox(),
          // Availability legend.
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LegendItem(
                label: 'Has available times',
                dotColor: AppPalette.success,
              ),
              if (closedOnSundays)
                _LegendItem(
                  label: 'Closed on Sundays',
                  icon: Icons.block_rounded,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// The "has open times" indicator colour (AppPalette.success).
const Color _openGreen = AppPalette.success;

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.surfaceMuted,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            child: Icon(icon, size: 20, color: tokens.mutedStrong),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.cellHeight,
    required this.dotSize,
    required this.onTap,
  });

  final ServiceCalendarDay day;
  final double cellHeight;
  final double dotSize;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final inMonth = day.inCurrentMonth;
    final selectable = day.isSelectable;
    final selected = day.isSelected;

    // Disabled / muted styling for past, out-of-month, unavailable and
    // closed-Sunday cells. Availability dot only for real open slots.
    final Color textColor;
    if (!inMonth) {
      textColor = tokens.faint.withValues(alpha: 0.4);
    } else if (selected) {
      textColor = tokens.onBrand;
    } else if (!selectable) {
      textColor = tokens.faint;
    } else {
      textColor = tokens.ink;
    }

    return Semantics(
      button: selectable,
      selected: selected,
      enabled: selectable,
      label:
          '${day.date.day} ${ServiceScheduling.formatMonthYear(day.date)}'
          '${day.hasAvailableSlots ? ', has available times' : ''}'
          '${!selectable ? ', unavailable' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selectable ? () => onTap(day.date) : null,
        child: SizedBox(
          height: cellHeight,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? tokens.brand : Colors.transparent,
                  ),
                  child: Text(
                    '${day.date.day}',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 12.5.sp,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ),
                SizedBox(height: 2),
                // Small green dot under dates that have available slots.
                Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (day.hasAvailableSlots && inMonth && !selected)
                        ? _openGreen
                        : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, this.dotColor, this.icon});

  final String label;
  final Color? dotColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dotColor != null)
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
          )
        else if (icon != null)
          Icon(icon, size: 13, color: tokens.muted),
        6.w.widthBox(),
        Text(
          label,
          style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
        ),
      ],
    );
  }
}

/// Uppercase 3-letter weekday labels (Monday-first indexing, Dart weekday=1).
const List<String> _weekdayShort = <String>[
  'MON',
  'TUE',
  'WED',
  'THU',
  'FRI',
  'SAT',
  'SUN',
];

/// Abbreviated month names, matching the app's own style.
const List<String> _monthShort = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Variant B: horizontal date-card picker.
///
/// A separate presentation-only implementation placed at the same location as
/// [ServiceDatePicker]. It reuses the exact same state, callbacks and
/// availability rules ([ServiceScheduling]) -- no new controller, no duplicate
/// date-selection logic, no extra API calls. Switchable by commenting out one
/// variant and uncommenting the other at the call site.
class HorizontalDateCardPicker extends StatelessWidget {
  const HorizontalDateCardPicker({
    required this.service,
    required this.selectedDate,
    required this.visibleMonth,
    required this.closedOnSundays,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDateSelected,
    this.today,
    super.key,
  });

  final CondoService service;
  final DateTime? selectedDate;

  /// Month currently shown (any day in the month; normalized internally).
  final DateTime visibleMonth;

  /// Whether the service is closed on Sundays (disables Sundays).
  final bool closedOnSundays;

  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDateSelected;

  /// Injectable "today" for testing; defaults to the real current date.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final month = ServiceScheduling.firstOfMonth(visibleMonth);
    final days = ServiceScheduling.buildMonthCalendar(
      service,
      month,
      selectedDate: selectedDate,
      now: today,
      closedOnSundays: closedOnSundays,
    ).where((d) => d.inCurrentMonth).toList();

    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           Text(
            'Schedule',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.sp,
              color: tokens.ink,
            ),
          ),
          4.h.heightBox(),
          Text(
            'Choose a preferred date and time',
            style: TextStyle(color: tokens.muted, fontSize: 12.sp),
          ),
          10.h.heightBox(),
          // Previous / Next month navigation + current month/year.
          Row(
            children: [
              _NavButton(
                key: const Key('service-horizontal-prev-month'),
                icon: Icons.chevron_left_rounded,
                tooltip: 'Previous month',
                onPressed: onPreviousMonth,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    ServiceScheduling.formatMonthYear(month),
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              _NavButton(
                key: const Key('service-horizontal-next-month'),
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next month',
                onPressed: onNextMonth,
              ),
            ],
          ),
          12.h.heightBox(),
          // Horizontally scrollable date cards; auto-rebuilds when the visible
          // month changes. A horizontal ListView applies a *tight* cross-axis
          // constraint equal to this height to every child, so this bound must
          // fit `_DateCard`'s natural height (no per-card `height`).
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              itemCount: days.length,
              separatorBuilder: (_, _) => SizedBox(width: 8.w),
              itemBuilder: (context, index) {
                final day = days[index];
                return _DateCard(
                  key: Key('service-horizontal-day-${day.key}'),
                  day: day,
                  weekdayLabel: _weekdayShort[day.date.weekday - 1],
                  monthLabel: _monthShort[day.date.month - 1],
                  onTap: onDateSelected,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// `_DateChip`-style horizontal date card.
///
/// Visual design: width 62, rounded `18.r`, selected `tokens.brand` /
/// unselected `tokens.surface`, border 1.5 brand / 1 border, vertical padding
/// 10, `Material` + `InkWell`. Three vertically arranged labels (weekday /
/// day / month) plus the preserved availability dot. Presentation only; reuses
/// [ServiceCalendarDay], keeps `Semantics`, disabled-date behavior and the
/// existing `onDateSelected` callback. No fixed height is forced.
class _DateCard extends StatelessWidget {
  const _DateCard({
    required this.day,
    required this.weekdayLabel,
    required this.monthLabel,
    required this.onTap,
    super.key,
  });

  final ServiceCalendarDay day;
  final String weekdayLabel;
  final String monthLabel;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final selectable = day.isSelectable; // not past / not closed / has slots
    final selected = day.isSelected;

    final weekdayColor = selected ? tokens.onBrand : tokens.muted;
    final dayColor = selected ? tokens.onBrand : tokens.ink;
    final monthColor = selected
        ? tokens.onBrand.withValues(alpha: 0.85)
        : tokens.muted;

    final radius = BorderRadius.circular(18.r);

    return Semantics(
      button: selectable,
      selected: selected,
      enabled: selectable,
      label:
          '${weekdayLabel.toUpperCase()} ${day.date.day} $monthLabel'
          '${day.hasAvailableSlots ? ', has open times' : ''}'
          '${!selectable ? ', unavailable' : ''}',
      child: Opacity(
        // Disabled / unavailable dates are muted + not tappable.
        opacity: selectable ? 1.0 : 0.45,
        child: Material(
          color: selected ? tokens.brand : tokens.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: selectable ? () => onTap(day.date) : null,
            borderRadius: radius,
            child: Container(
              width: 62,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: selected ? tokens.brand : tokens.border,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      weekdayLabel.toUpperCase(),
                      style: TextStyle(
                        color: weekdayColor,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '${day.date.day}',
                      style: TextStyle(
                        color: dayColor,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      monthLabel,
                      style: TextStyle(
                        color: monthColor,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    // Preserved availability indicator.
                    SizedBox(height: 4.h),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (day.hasAvailableSlots && !selected)
                            ? _openGreen
                            : Colors.transparent,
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
