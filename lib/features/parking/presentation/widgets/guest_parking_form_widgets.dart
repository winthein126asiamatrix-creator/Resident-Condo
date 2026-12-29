import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/guest_parking_display_status.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../../domain/entities/parking_visitor.dart';
import 'guest_parking_reservation_widgets.dart';
import '../../../../core/utils/condo_time.dart';

/// `45 min`, `2 h`, `2 h 30 min`, `1 d 4 h`.
///
/// Minutes are dropped once the duration spans a day so the label stays short.
/// A negative duration (departure before arrival) renders as an empty string;
/// the caller shows the validation message instead.
String formatParkingDuration(Duration duration) {
  if (duration.isNegative) return '';
  final totalMinutes = duration.inMinutes;
  if (totalMinutes < 60) return '$totalMinutes min';
  final days = totalMinutes ~/ (24 * 60);
  final hours = (totalMinutes % (24 * 60)) ~/ 60;
  final minutes = totalMinutes % 60;
  final parts = <String>[
    if (days > 0) '$days d',
    if (hours > 0) '$hours h',
    if (days == 0 && minutes > 0) '$minutes min',
  ];
  return parts.join(' ');
}

/// `Sep 26, 2026 · 8:35 PM` for an absolute instant, displayed in the condo
/// timezone (Asia/Yangon).
String formatParkingDateTime(DateTime value) => formatCondoTime(value);

/// The requested range is usable only when both ends exist and the departure
/// is strictly after the arrival.
bool isValidParkingSchedule(DateTime? arrival, DateTime? departure) {
  return arrival != null && departure != null && departure.isAfter(arrival);
}

/// Resident-facing label and colour for one spot's availability.
///
/// The mapping mirrors the availability service reasons; it never invents a
/// state the data does not report.
({String label, Color color}) parkingSpotStatus(
  ParkingAvailabilityEntry entry,
) {
  if (entry.isAvailable) {
    return (label: 'Available', color: AppStatusTone.available.fill);
  }
  switch (entry.unavailableReason) {
    case 'reserved':
      return (label: 'Reserved', color: AppStatusTone.reserved.fill);
    case 'occupied':
      return (label: 'Occupied', color: AppStatusTone.occupied.fill);
    case 'blocked':
      return (label: 'Blocked', color: AppStatusTone.neutral.fill);
    case 'inactive':
      return (label: 'Inactive', color: AppStatusTone.neutral.fill);
    default:
      return (label: 'Unavailable', color: AppStatusTone.neutral.fill);
  }
}

/// Section heading used by the guest registration form.
class GuestFormSectionHeader extends StatelessWidget {
  const GuestFormSectionHeader({
    required this.icon,
    required this.title,
    this.caption,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: tokens.brandTint,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(icon, size: 18, color: tokens.brand),
        ),
        10.w.widthBox(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: tokens.ink,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              if (caption != null) ...[
                1.h.heightBox(),
                Text(
                  caption!,
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// One selectable parking spot in the guest registration form.
class GuestSpotCard extends StatelessWidget {
  const GuestSpotCard({
    required this.entry,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ParkingAvailabilityEntry entry;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final status = parkingSpotStatus(entry);
    final available = entry.isAvailable;
    return AppCard(
      onTap: onTap,
      color: selected ? tokens.brandTint : null,
      borderColor: selected ? tokens.brand : null,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (selected ? tokens.brand : status.color).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              Icons.local_parking_rounded,
              size: 20,
              color: selected ? tokens.brand : status.color,
            ),
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.space.slot,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    8.w.widthBox(),
                    AppStatusPill(
                      label: status.label,
                      color: status.color,
                      textColor: Colors.white,
                      dense: true,
                    ),
                  ],
                ),
                3.h.heightBox(),
                Text(
                  entry.space.level,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              ],
            ),
          ),
          if (selected)
            Icon(Icons.check_circle_rounded, color: tokens.brand, size: 22)
          else if (available)
            Icon(
              Icons.add_circle_outline_rounded,
              color: tokens.muted,
              size: 20,
            ),
        ],
      ),
    );
  }
}

/// Read-only review of the chosen guest reservation before submitting.
class GuestReservationSummary extends StatelessWidget {
  const GuestReservationSummary({
    required this.spotLabel,
    required this.arrivalAt,
    required this.departureAt,
    super.key,
  });

  final String spotLabel;
  final DateTime arrivalAt;
  final DateTime departureAt;

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: 'Reservation summary',
      subtitle: 'Review before confirming',
      child: Column(
        children: [
          AppLabelValueRow(
            label: 'Parking spot',
            value: spotLabel,
            emphasize: true,
          ),
          AppLabelValueRow(
            label: 'Arrival',
            value: formatParkingDateTime(arrivalAt),
          ),
          AppLabelValueRow(
            label: 'Expected departure',
            value: formatParkingDateTime(departureAt),
          ),
          AppLabelValueRow(
            label: 'Duration',
            value: formatParkingDuration(departureAt.difference(arrivalAt)),
          ),
        ],
      ),
    );
  }
}

/// Polished post-reservation confirmation.
Future<void> showGuestReservationConfirmedSheet(
  BuildContext context, {
  required GuestParkingReservation reservation,
}) {
  final tokens = AppThemeTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            16.h.heightBox(),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.brandTint,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: tokens.brand,
                    size: 22,
                  ),
                ),
                12.w.widthBox(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reservation confirmed',
                        style: TextStyle(
                          color: tokens.ink,
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      2.h.heightBox(),
                      Text(
                        '${reservation.spotLabel} is reserved for your guest.',
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            16.h.heightBox(),
            AppSectionCard(
              title: 'Guest reservation',
              child: Column(
                children: [
                  AppLabelValueRow(
                    label: 'Visitor',
                    value: reservation.visitorName,
                  ),
                  AppLabelValueRow(
                    label: 'Parking spot',
                    value: reservation.spotLabel,
                    emphasize: true,
                  ),
                  AppLabelValueRow(
                    label: 'Arrival',
                    value: formatParkingDateTime(reservation.arrivalAt),
                  ),
                  AppLabelValueRow(
                    label: 'Expected departure',
                    value: formatParkingDateTime(
                      reservation.expectedDepartureAt,
                    ),
                  ),
                  AppLabelValueRow(
                    label: 'Duration',
                    value: formatParkingDuration(
                      reservation.expectedDepartureAt.difference(
                        reservation.arrivalAt,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            16.h.heightBox(),
            AppPrimaryAction(
              key: const Key('guest-reservation-done'),
              label: 'Done',
              icon: Icons.check_rounded,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: tokens.border,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
    );
  }
}

/// What the resident chose after a successful registration.
enum VisitorRegistrationNextAction { viewVisitor, downloadPass }

/// Success state after `POST /parking/visitors`.
///
/// Deliberately never says a parking slot was assigned: with a vehicle the
/// backend only creates an unassigned request.
Future<VisitorRegistrationNextAction?>
showVisitorRegistrationConfirmedSheet(
  BuildContext context, {
  required VisitorRegistrationResponse response,
  required VisitorRegistrationRequest registration,
}) {
  final tokens = AppThemeTokens.of(context);
  final request = response.request;
  final visitorName = response.visitor.name.trim().isEmpty
      ? registration.name
      : response.visitor.name;
  return showModalBottomSheet<VisitorRegistrationNextAction>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            16.h.heightBox(),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.brandTint,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.person_add_alt_1_rounded,
                    color: tokens.brand,
                    size: 22,
                  ),
                ),
                12.w.widthBox(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Visitor registered',
                        style: TextStyle(
                          color: tokens.ink,
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      2.h.heightBox(),
                      Text(
                        'The visit is saved for your unit.',
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            16.h.heightBox(),
            AppSectionCard(
              title: 'Visitor registration',
              child: Column(
                children: [
                  AppLabelValueRow(
                    label: 'Visitor',
                    value: visitorName,
                    emphasize: true,
                  ),
                  if ((registration.phone ?? '').trim().isNotEmpty)
                    AppLabelValueRow(
                      label: 'Phone',
                      value: registration.phone!.trim(),
                    ),
                  AppLabelValueRow(
                    label: 'Arrival',
                    value: formatParkingDateTime(registration.visitFrom),
                  ),
                  AppLabelValueRow(
                    label: 'Expected departure',
                    value: formatParkingDateTime(registration.visitTo),
                  ),
                  if ((registration.plateNumber ?? '').trim().isNotEmpty)
                    AppLabelValueRow(
                      label: 'Vehicle plate',
                      value: registration.plateNumber!.trim().toUpperCase(),
                    ),
                ],
              ),
            ),
            if (request != null) ...[
              12.h.heightBox(),
              AppSectionCard(
                title: 'Parking request',
                child: Column(
                  children: [
                    AppLabelValueRow(
                      label: 'Request',
                      value: request.id == null ? '–' : '#${request.id}',
                    ),
                    AppLabelValueRow(
                      label: 'Status',
                      valueWidget: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GuestParkingRequestStatusPill(
                            status: GuestParkingDisplayStatus.fromRawState(
                              request.stateValue,
                            ),
                          ),
                          if (request.stateValue.isNotEmpty) ...[
                            6.w.widthBox(),
                            Text(
                              '(${request.stateLabel})',
                              style: TextStyle(
                                color: tokens.muted,
                                fontSize: 14.sp,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    AppLabelValueRow(
                      label: 'Slot',
                      value: request.hasAssignedSlot
                          ? request.slot!
                          : 'Not assigned yet',
                    ),
                  ],
                ),
              ),
              10.h.heightBox(),
              Text(
                request.hasAssignedSlot
                    ? 'Slot ${request.slot} is assigned to this visit.'
                    : 'No parking slot is assigned yet. Choose one from the '
                          'parking request when you are ready.',
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 12.sp,
                  height: 1.35,
                ),
              ),
            ],
            if (response.availableSlotsCount != null) ...[
              10.h.heightBox(),
              Row(
                children: [
                  Icon(
                    Icons.local_parking_outlined,
                    size: 14,
                    color: tokens.muted,
                  ),
                  6.w.widthBox(),
                  Expanded(
                    child: Text(
                      'Visitor slots free for these times: '
                      '${response.availableSlotsCount}',
                      style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                    ),
                  ),
                ],
              ),
            ],
            16.h.heightBox(),
            if (response.visitor.id != null) ...[
              AppOutlinedButton(
                key: const Key('guest-registration-view'),
                label: 'View visitor',
                icon: Icons.person_search_outlined,
                onPressed: () => Navigator.of(
                  sheetContext,
                ).pop(VisitorRegistrationNextAction.viewVisitor),
              ),
              10.h.heightBox(),
              AppOutlinedButton(
                key: const Key('guest-registration-pass'),
                label: 'Download visitor pass',
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () => Navigator.of(
                  sheetContext,
                ).pop(VisitorRegistrationNextAction.downloadPass),
              ),
              10.h.heightBox(),
            ],
            AppPrimaryAction(
              key: const Key('guest-registration-done'),
              label: 'Done',
              icon: Icons.check_rounded,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(sheetContext).pop();
              },
            ),
          ],
        ),
      ),
    ),
  );
}
