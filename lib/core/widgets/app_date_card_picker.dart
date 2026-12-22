import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:test/core/theme/app_radius.dart';

import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/sized_box_extensions.dart';

/// Horizontal date card selector shared by the booking and visitor forms.
///
/// Only the days of [visibleMonth] are generated (never an unbounded date
/// range), with previous/next month navigation bounded to January 2000 -
/// December 2100 by the caller's range checks. Dates before
/// [firstAllowedDate] stay visible but are disabled.
///
/// The scroll position only moves to reveal the selected date when it is
/// actually out of view, and never re-scrolls on unrelated rebuilds.
class AppDateCardPicker extends StatefulWidget {
  const AppDateCardPicker({
    required this.title,
    required this.selectedDate,
    required this.visibleMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDateSelected,
    required this.keyPrefix,
    this.firstAllowedDate,
    this.fieldKey,
    this.icon = Icons.event_rounded,
    this.enabled = true,
    super.key,
  });

  /// Small heading above the month navigation, e.g. `Arrival`.
  final String title;

  final DateTime? selectedDate;

  /// Any day in the month to display.
  final DateTime visibleMonth;

  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDateSelected;

  /// Dates before this are visible but disabled.
  ///
  /// The departure selector passes the arrival date: an earlier departure can
  /// never produce a valid reservation.
  final DateTime? firstAllowedDate;

  /// Key for the month header, keeping the form's existing field keys.
  final Key? fieldKey;

  /// Prefix for the month buttons and day cards, e.g. `guest-arrival`.
  final String keyPrefix;

  /// Leading icon in the section heading.
  final IconData icon;

  /// When false, month navigation and day selection are disabled.
  final bool enabled;

  @override
  State<AppDateCardPicker> createState() => _AppDateCardPickerState();
}

class _AppDateCardPickerState extends State<AppDateCardPicker> {
  final ScrollController _scrollController = ScrollController();
  String? _scrollSignature;
  bool _scrollScheduled = false;
  int _scrollRequest = 0;

  static const double _cardWidth = 62;
  static const double _separatorWidth = 8;
  static const double _listPadding = 2;

  static final DateTime _firstMonth = DateTime(2000, 1);
  static final DateTime _lastMonth = DateTime(2100, 12);

  double get _itemExtent => _cardWidth + _separatorWidth.w;

  DateTime get _month =>
      DateTime(widget.visibleMonth.year, widget.visibleMonth.month);

  List<DateTime> get _days {
    final month = _month;
    // Day zero of the next month is the last day of this one, which handles
    // 28/29/30/31 days and leap years.
    final dayCount = DateTime(month.year, month.month + 1, 0).day;
    return [
      for (var day = 1; day <= dayCount; day++)
        DateTime(month.year, month.month, day),
    ];
  }

  DateTime? get _firstAllowedDate {
    final value = widget.firstAllowedDate;
    if (value == null) return null;
    return DateTime(value.year, value.month, value.day);
  }

  @override
  void dispose() {
    _scrollRequest++;
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleScrollToSelected(List<DateTime> days) {
    final selected = widget.selectedDate;
    if (selected == null) return;
    final index = days.indexWhere(
      (day) =>
          day.year == selected.year &&
          day.month == selected.month &&
          day.day == selected.day,
    );
    if (index < 0) return;

    final signature =
        '${selected.toIso8601String()}|'
        '${_month.year}-${_month.month}|${days.length}';
    if (signature == _scrollSignature || _scrollScheduled) return;

    _scrollSignature = signature;
    _scrollScheduled = true;
    final request = ++_scrollRequest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          request != _scrollRequest ||
          !_scrollController.hasClients ||
          !_scrollController.position.hasContentDimensions) {
        _scrollScheduled = false;
        return;
      }
      final position = _scrollController.position;
      final viewport = position.viewportDimension;
      final currentOffset = position.pixels;
      final minOffset = position.minScrollExtent;
      final maxOffset = position.maxScrollExtent < minOffset
          ? minOffset
          : position.maxScrollExtent;
      final cardLeft = _listPadding + index * _itemExtent;
      final cardRight = cardLeft + _cardWidth;

      // Reveal only as much as needed; never center or reset the list.
      double? targetOffset;
      if (cardLeft < currentOffset) {
        targetOffset = cardLeft;
      } else if (cardRight > currentOffset + viewport) {
        targetOffset = cardRight - viewport;
      }
      if (targetOffset != null) {
        final target = targetOffset.clamp(minOffset, maxOffset);
        if (target != currentOffset) {
          _scrollController.jumpTo(target);
        }
      }
      _scrollScheduled = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final days = _days;
    final month = _month;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final firstAllowed = _firstAllowedDate;
    _scheduleScrollToSelected(days);

    final canGoPrevious = widget.enabled && month.isAfter(_firstMonth);
    final canGoNext = widget.enabled && month.isBefore(_lastMonth);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
             Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: tokens.brandTint,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(widget.icon, size: 18, color: tokens.brand),
        ),
        10.widthBox(),
            Text(
              widget.title,
              style: TextStyle(
                color: tokens.mutedStrong,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        6.h.heightBox(),
        Row(
          key: widget.fieldKey,
          children: [
            _NavButton(
              key: Key('${widget.keyPrefix}-prev-month'),
              icon: Icons.chevron_left_rounded,
              tooltip: 'Previous month',
              onPressed: canGoPrevious ? widget.onPreviousMonth : null,
            ),
            Expanded(
              child: Center(
                child: Text(
                  AppDates.formatMonthYear(month),
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            _NavButton(
              key: Key('${widget.keyPrefix}-next-month'),
              icon: Icons.chevron_right_rounded,
              tooltip: 'Next month',
              onPressed: canGoNext ? widget.onNextMonth : null,
            ),
          ],
        ),
        10.h.heightBox(),
        Builder(
          builder: (context) {
            // The cards keep a fixed 62 width, so the list grows vertically
            // with the text scale instead of overflowing the card content.
            final textScale = MediaQuery.textScalerOf(context)
                .scale(1)
                .clamp(1.0, 2.0);
            return SizedBox(
              height: 78 + (textScale - 1) * 46,
              child: ListView.builder(
                key: Key('${widget.keyPrefix}-date-scroll'),
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: _listPadding),
                itemCount: days.length,
                itemExtent: _itemExtent,
                itemBuilder: (context, index) {
                  final date = days[index];
                  final enabled =
                      firstAllowed == null || !date.isBefore(firstAllowed);
                  return Padding(
                    padding: EdgeInsets.only(
                      right: index == days.length - 1 ? 0 : _separatorWidth.w,
                    ),
                    child: _DateCard(
                      key: Key(
                        '${widget.keyPrefix}-date-'
                        '${date.year.toString().padLeft(4, '0')}-'
                        '${date.month.toString().padLeft(2, '0')}-'
                        '${date.day.toString().padLeft(2, '0')}',
                      ),
                      date: date,
                      locale: locale,
                      selected:
                          widget.selectedDate != null &&
                          widget.selectedDate!.year == date.year &&
                          widget.selectedDate!.month == date.month &&
                          widget.selectedDate!.day == date.day,
                      enabled: widget.enabled && enabled,
                      onTap: () => widget.onDateSelected(date),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final enabled = onPressed != null;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        icon,
        size: 20,
        color: enabled ? tokens.mutedStrong : tokens.faint,
      ),
    );
  }
}

class _DateCard extends StatelessWidget {
  const _DateCard({
    required this.date,
    required this.locale,
    required this.selected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final DateTime date;
  final String locale;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final radius = BorderRadius.circular(18.r);
    final weekday = AppDates.weekdayShort(date, locale: locale);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '$weekday ${date.day}',
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          color: selected ? tokens.brandTint : tokens.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekday,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? tokens.brand : tokens.muted,
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  4.h.heightBox(),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      color: selected ? tokens.brand : tokens.ink,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                  5.h.heightBox(),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? tokens.brand : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
