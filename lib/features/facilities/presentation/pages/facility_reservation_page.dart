import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/facility.dart';
import '../../domain/entities/facility_availability.dart';
import '../controllers/facility_controller.dart';
import '../widgets/facility_labels.dart';

/// Flexible time selection backed entirely by the Facilities availability API.
///
/// The page never generates start times or durations. It lists the server's
/// booking window and available start times, then shows only the durations
/// attached to the selected start time.
class FacilityReservationPage extends StatefulWidget {
  const FacilityReservationPage({super.key});

  @override
  State<FacilityReservationPage> createState() =>
      _FacilityReservationPageState();
}

class _FacilityReservationPageState extends State<FacilityReservationPage> {
  final FacilityController controller = Get.find<FacilityController>();

  @override
  void initState() {
    super.initState();
    // Load only when this booking screen opens, never on app startup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final facility = controller.selectedFacility.value;
      if (facility != null) {
        controller.startBooking(facility: facility);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Reserve facility',
        subtitle: 'Choose date, guests and start time',
        onBack: () => Get.back<void>(),
      ),
      body: Obx(() {
        final facility = controller.selectedFacility.value;
        if (facility == null) {
          return AppStateMessage(
            title: 'No facility selected',
            message: 'Choose a facility before continuing.',
            icon: Icons.event_available_outlined,
            actionLabel: 'Back to facilities',
            onAction: () => Get.offNamed(AppRoutes.home),
          );
        }

        final availability = controller.availability.value;
        if (availability == null) {
          final error = controller.availabilityError.value;
          if (error != null) {
            return AppStateMessage(
              key: const Key('availability-initial-error'),
              title: 'Unable to load availability',
              message: error,
              icon: Icons.event_busy_outlined,
              actionLabel: 'Try again',
              onAction: controller.retryAvailability,
            );
          }
          return const Center(
            child: CircularProgressIndicator(key: Key('availability-loading')),
          );
        }

        return ListView(
          key: const Key('facility-reservation-scroll'),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.pageTop,
            AppSpacing.gutter,
            AppSpacing.pageBottom,
          ),
          children: [
            _SelectedFacilityCard(
              facility: facility,
              availability: availability,
            ),
            AppSpacing.sectionGap.h.heightBox(),
            _SectionLabel(label: 'Select a date'),
            AppSpacing.fieldLabelGap.h.heightBox(),
            _DateSelector(
              dates: controller.availableDates,
              selected: controller.selectedDate.value,
              onSelected: controller.selectDate,
            ),
            AppSpacing.sectionGap.h.heightBox(),
            _SectionLabel(label: 'Guests'),
            AppSpacing.fieldLabelGap.h.heightBox(),
            _GuestCountSelector(
              guestCount: controller.selectedGuestCount.value,
              minCapacity: availability.minCapacity,
              maxCapacity: availability.maxCapacity,
              enabled: availability.isActive,
              onDecrement: controller.decrementGuestCount,
              onIncrement: controller.incrementGuestCount,
            ),
            AppSpacing.sectionGap.h.heightBox(),
            _SectionLabel(label: 'Start time'),
            AppSpacing.fieldLabelGap.h.heightBox(),
            _StartTimeSection(
              availability: availability,
              selectedStartAt: controller.selectedStartAt.value,
              guestCount: controller.selectedGuestCount.value,
              isLoading: controller.isAvailabilityLoading.value,
              error: controller.availabilityError.value,
              onRetry: controller.retryAvailability,
              onSelected: controller.selectStartTime,
            ),
            AppSpacing.sectionGap.h.heightBox(),
            _SectionLabel(label: 'Duration'),
            AppSpacing.fieldLabelGap.h.heightBox(),
            _DurationSection(
              selectedStart: controller.selectedStartEntry,
              selectedDuration: controller.selectedDurationMinutes.value,
              onSelected: controller.selectDuration,
            ),
            20.h.heightBox(),
            _BookingSummary(
              facility: facility,
              date: controller.selectedDateLong,
              timezone: availability.timezone,
              guestCount: controller.selectedGuestCount.value,
              startTime: controller.selectedStartEntry == null
                  ? null
                  : FacilityInstantLabel.timeLabel(
                      controller.selectedStartEntry!.startAt,
                    ),
              durationMinutes: controller.selectedDurationMinutes.value,
            ),
            14.h.heightBox(),
            _PendingNotice(),
            if (controller.errorMessage.value != null) ...[
              12.h.heightBox(),
              _MessageCard(
                key: const Key('booking-error'),
                message: controller.errorMessage.value!,
                icon: Icons.error_outline_rounded,
                color: AppPalette.danger,
              ),
            ],
            20.h.heightBox(),
            AppPrimaryAction(
              key: const Key('confirm-reservation'),
              onPressed: controller.canSubmitReservation
                  ? () => _confirm(context)
                  : null,
              isLoading: controller.isBooking.value,
              label: 'Submit Reservation Request',
              icon: Icons.event_available_rounded,
            ),
            if (!controller.canSubmitReservation) ...[
              10.h.heightBox(),
              Text(
                controller.submissionHint ??
                    'Complete all selections to continue.',
                key: const Key('reservation-submit-hint'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: controller.availability.value?.isActive == false
                      ? AppPalette.danger
                      : AppThemeTokens.of(context).muted,
                  fontSize: 14.sp,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        );
      }),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    if (!controller.canSubmitReservation) return;
    final facility = controller.selectedFacility.value;
    final entry = controller.selectedStartEntry;
    final duration = controller.selectedDurationMinutes.value;
    final guest = controller.selectedGuestCount.value;
    final availability = controller.availability.value;
    if (facility == null ||
        entry == null ||
        duration == null ||
        guest == null ||
        availability == null) {
      return;
    }
    controller.errorMessage.value = null;

    final confirmed = await showAppConfirmSummaryDialog(
      context,
      title: 'Submit Reservation Request',
      message: 'Management will review availability and capacity before confirming this reservation.',
      icon: Icons.event_available_rounded,
      summary: [
        AppSummaryRow(
          label: 'Facility',
          value: displayFacilityName(facility.name),
          emphasis: true,
        ),
        AppSummaryRow(label: 'Date', value: controller.selectedDateLong),
        AppSummaryRow(label: 'Guests', value: '$guest'),
        AppSummaryRow(
          label: 'Start time',
          value: FacilityInstantLabel.timeLabel(entry.startAt),
        ),
        AppSummaryRow(
          label: 'Duration',
          value: FacilityInstantLabel.durationLabel(duration),
        ),
        AppSummaryRow(label: 'Timezone', value: availability.timezone),
      ],
      confirmLabel: 'Submit Request',
      onConfirm: () async {
        final reservation = await controller.submitReservation();
        if (reservation == null) {
          return AppConfirmResult.failure(
            controller.errorMessage.value ??
                'Unable to submit the reservation request.',
          );
        }
        return AppConfirmResult.success();
      },
    );

    if (!confirmed) return;
    final reservation = controller.bookingSuccess.value;
    if (reservation != null) {
      Get.offNamed(AppRoutes.bookingConfirmed, arguments: reservation);
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Text(
      label,
      style: TextStyle(
        color: tokens.ink,
        fontSize: 16.sp,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    );
  }
}

class _SelectedFacilityCard extends StatelessWidget {
  const _SelectedFacilityCard({
    required this.facility,
    required this.availability,
  });

  final Facility facility;
  final FacilityAvailability availability;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: tokens.brandBorder),
        boxShadow: tokens.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 108,
            child: Image.asset(
              facility.imagePath,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) => Container(
                color: tokens.brand,
                child: Icon(
                  Icons.apartment_rounded,
                  color: Colors.white70,
                  size: 34,
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayFacilityName(facility.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  4.h.heightBox(),
                  Text(
                    facility.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.mutedStrong,
                      fontSize: 14.sp,
                    ),
                  ),
                  8.h.heightBox(),
                  Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 15,
                        color: tokens.muted,
                      ),
                      5.w.widthBox(),
                      Expanded(
                        child: Text(
                          '${availability.minCapacity}–${availability.maxCapacity} guests',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.mutedStrong,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  5.h.heightBox(),
                  Row(
                    children: [
                      Icon(Icons.public_rounded, size: 14, color: tokens.muted),
                      5.w.widthBox(),
                      Expanded(
                        child: Text(
                          availability.timezone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateSelector extends StatelessWidget {
  const _DateSelector({
    required this.dates,
    required this.selected,
    required this.onSelected,
  });

  final List<String> dates;
  final String? selected;
  final ValueChanged<String> onSelected;

  static const _months = <String>[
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

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    if (dates.isEmpty) {
      return Text(
        'No bookable dates are available for this facility.',
        style: TextStyle(color: tokens.muted),
      );
    }
    return SizedBox(
      height: 86,
      child: ListView.separated(
        key: const Key('facility-date-list'),
        scrollDirection: Axis.horizontal,
        itemCount: dates.length,
        separatorBuilder: (_, _) => 8.w.widthBox(),
        itemBuilder: (context, index) {
          final date = dates[index];
          final isSelected = date == selected;
          final parsed = FacilityLocalDate.tryParse(date);
          if (parsed == null) return const SizedBox.shrink();
          final weekday = AppDates.weekday(parsed).substring(0, 3);
          final tokens = AppThemeTokens.of(context);
          return Material(
            color: isSelected ? tokens.brand : tokens.surface,
            borderRadius: BorderRadius.circular(18.r),
            child: InkWell(
              key: Key('facility-date-$date'),
              onTap: () {
                vibrateNow();
                onSelected(date);
              },
              borderRadius: BorderRadius.circular(18.r),
              child: Container(
                width: 62,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(
                    color: isSelected ? tokens.brand : tokens.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      weekday.toUpperCase(),
                      style: TextStyle(
                        color: isSelected ? tokens.onBrand : tokens.muted,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    4.h.heightBox(),
                    Text(
                      parsed.day.toString(),
                      style: TextStyle(
                        color: isSelected ? tokens.onBrand : tokens.ink,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w600,
                        height: 1,
                      ),
                    ),
                    4.h.heightBox(),
                    Text(
                      _months[parsed.month - 1],
                      style: TextStyle(
                        color: isSelected
                            ? tokens.onBrand.withValues(alpha: 0.85)
                            : tokens.muted,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GuestCountSelector extends StatelessWidget {
  const _GuestCountSelector({
    required this.guestCount,
    required this.minCapacity,
    required this.maxCapacity,
    required this.enabled,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int? guestCount;
  final int minCapacity;
  final int maxCapacity;
  final bool enabled;
  final bool Function() onDecrement;
  final bool Function() onIncrement;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final count = guestCount;
    final canDecrement = enabled && count != null && count > minCapacity;
    final canIncrement = enabled && count != null && count < maxCapacity;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Number of guests',
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                3.h.heightBox(),
                Text(
                  '$minCapacity–$maxCapacity guests allowed',
                  style: TextStyle(color: tokens.muted, fontSize: 14.sp),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('guest-count-decrement'),
            onPressed: canDecrement
                ? () {
                    vibrateNow();
                    onDecrement();
                  }
                : null,
            tooltip: 'Fewer guests',
            icon: const Icon(Icons.remove_rounded),
            color: tokens.brand,
            disabledColor: tokens.faint,
          ),
          SizedBox(
            width: 32,
            child: Text(
              count?.toString() ?? '–',
              key: const Key('guest-count-value'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.ink,
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            key: const Key('guest-count-increment'),
            onPressed: canIncrement
                ? () {
                    vibrateNow();
                    onIncrement();
                  }
                : null,
            tooltip: 'More guests',
            icon: const Icon(Icons.add_rounded),
            color: tokens.brand,
            disabledColor: tokens.faint,
          ),
        ],
      ),
    );
  }
}

class _StartTimeSection extends StatelessWidget {
  const _StartTimeSection({
    required this.availability,
    required this.selectedStartAt,
    required this.guestCount,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onSelected,
  });

  final FacilityAvailability availability;
  final String? selectedStartAt;
  final int? guestCount;
  final bool isLoading;
  final String? error;
  final Future<void> Function() onRetry;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    if (isLoading) {
      return _MessageCard(
        key: const Key('availability-loading'),
        message: 'Checking available start times...',
        icon: Icons.hourglass_top_rounded,
        color: tokens.brand,
        trailing: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (error != null) {
      return _AvailabilityErrorCard(message: error!, onRetry: onRetry);
    }
    if (!availability.isActive) {
      return _MessageCard(
        key: const Key('facility-unavailable'),
        message:
            'This facility is currently ${availability.status} and cannot be booked.',
        icon: Icons.block_rounded,
        color: AppPalette.danger,
      );
    }
    final starts = availability.availableStartTimes;
    if (starts.isEmpty) {
      return _MessageCard(
        key: const Key('availability-empty'),
        message: 'No available start times for this date and guest count. Try another date or guest count.',
        icon: Icons.event_busy_outlined,
        color: tokens.mutedStrong,
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in starts)
          _StartTimeChip(
            key: Key('facility-start-${entry.startAt}'),
            entry: entry,
            selected: entry.startAt == selectedStartAt,
            enabled:
                guestCount == null || guestCount! <= entry.maxAvailableGuests,
            onTap: () => onSelected(entry.startAt),
          ),
      ],
    );
  }
}

class _StartTimeChip extends StatelessWidget {
  const _StartTimeChip({
    super.key,
    required this.entry,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final FacilityAvailableStartTime entry;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final foreground = selected
        ? tokens.onBrand
        : enabled
        ? tokens.ink
        : tokens.muted;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: selected ? tokens.brand : tokens.surface,
        borderRadius: BorderRadius.circular(14.r),
        child: InkWell(
          onTap: enabled
              ? () {
                  vibrateNow();
                  onTap();
                }
              : null,
          borderRadius: BorderRadius.circular(14.r),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: selected ? tokens.brand : tokens.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FacilityInstantLabel.timeLabel(entry.startAt),
                  style: TextStyle(
                    color: foreground,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                2.h.heightBox(),
                Text(
                  'Up to ${entry.maxAvailableGuests} guests',
                  style: TextStyle(
                    color: selected
                        ? tokens.onBrand.withValues(alpha: 0.85)
                        : tokens.muted,
                    fontSize: 14.sp,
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

class _DurationSection extends StatelessWidget {
  const _DurationSection({
    required this.selectedStart,
    required this.selectedDuration,
    required this.onSelected,
  });

  final FacilityAvailableStartTime? selectedStart;
  final int? selectedDuration;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final start = selectedStart;
    if (start == null) {
      return Text(
        'Select a start time to see its available durations.',
        key: const Key('duration-hint'),
        style: TextStyle(color: tokens.muted, fontSize: 14.sp),
      );
    }
    return Wrap(
      key: Key('facility-durations-${start.startAt}'),
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final minutes in start.allowedDurationsMinutes)
          _SelectableChip(
            key: Key('facility-duration-$minutes'),
            label: FacilityInstantLabel.durationLabel(minutes),
            selected: minutes == selectedDuration,
            tokens: tokens,
            onTap: () {
              vibrateNow();
              onSelected(minutes);
            },
          ),
      ],
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? tokens.brand : tokens.surface,
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: selected ? tokens.brand : tokens.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? tokens.onBrand : tokens.ink,
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingSummary extends StatelessWidget {
  const _BookingSummary({
    required this.facility,
    required this.date,
    required this.timezone,
    required this.guestCount,
    required this.startTime,
    required this.durationMinutes,
  });

  final Facility facility;
  final String date;
  final String timezone;
  final int? guestCount;
  final String? startTime;
  final int? durationMinutes;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      key: const Key('facility-booking-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: tokens.border),
        boxShadow: tokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18, color: tokens.brand),
              8.w.widthBox(),
              Text(
                'Reservation summary',
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          12.h.heightBox(),
          _SummaryRow(
            label: 'Facility',
            value: displayFacilityName(facility.name),
          ),
          _SummaryRow(label: 'Date', value: date),
          _SummaryRow(
            label: 'Guests',
            value: guestCount?.toString() ?? 'Not selected',
            muted: guestCount == null,
          ),
          _SummaryRow(
            label: 'Start time',
            value: startTime ?? 'Not selected',
            muted: startTime == null,
          ),
          _SummaryRow(
            label: 'Duration',
            value: durationMinutes == null
                ? 'Not selected'
                : FacilityInstantLabel.durationLabel(durationMinutes),
            muted: durationMinutes == null,
          ),
          _SummaryRow(label: 'Timezone', value: timezone),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: tokens.muted, fontSize: 14.sp),
            ),
          ),
          12.w.widthBox(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: muted ? tokens.muted : tokens.ink,
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return _MessageCard(
      key: const Key('pending-approval-notice'),
      message: 'Reservations start as pending. Capacity is only reserved after management confirms your request.',
      icon: Icons.info_outline_rounded,
      color: tokens.brand,
    );
  }
}

class _AvailabilityErrorCard extends StatelessWidget {
  const _AvailabilityErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      key: const Key('availability-error'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: AppPalette.danger,
              ),
              8.w.widthBox(),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: AppPalette.danger,
                    fontSize: 14.sp,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          8.h.heightBox(),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('availability-retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Try again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: tokens.brand,
                side: BorderSide(color: tokens.border),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    super.key,
    required this.message,
    required this.icon,
    required this.color,
    this.trailing,
  });

  final String message;
  final IconData icon;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          9.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 14.sp,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (trailing != null) ...[9.w.widthBox(), trailing!],
        ],
      ),
    );
  }
}
