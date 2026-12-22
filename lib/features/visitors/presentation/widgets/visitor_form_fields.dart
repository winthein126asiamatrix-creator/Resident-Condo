import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/utils/text_input_formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_date_card_picker.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';

/// Arrival/departure date cards and time pickers for the Visitor form.
class VisitorScheduleFields extends StatelessWidget {
  const VisitorScheduleFields({
    required this.arrivalDate,
    required this.arrivalTime,
    required this.departureDate,
    required this.departureTime,
    required this.arrivalMonth,
    required this.departureMonth,
    required this.onArrivalMonthChanged,
    required this.onDepartureMonthChanged,
    required this.onArrivalDateSelected,
    required this.onDepartureDateSelected,
    required this.onArrivalTimePressed,
    required this.onDepartureTimePressed,
    this.arrivalFirstAllowedDate,
    this.departureFirstAllowedDate,
    this.durationLabel,
    this.errorText,
    this.enabled = true,
    super.key,
  });

  final DateTime? arrivalDate;
  final TimeOfDay? arrivalTime;
  final DateTime? departureDate;
  final TimeOfDay? departureTime;
  final DateTime arrivalMonth;
  final DateTime departureMonth;
  final ValueChanged<int> onArrivalMonthChanged;
  final ValueChanged<int> onDepartureMonthChanged;
  final ValueChanged<DateTime> onArrivalDateSelected;
  final ValueChanged<DateTime> onDepartureDateSelected;
  final VoidCallback onArrivalTimePressed;
  final VoidCallback onDepartureTimePressed;

  /// Earliest selectable calendar date for each picker.
  final DateTime? arrivalFirstAllowedDate;
  final DateTime? departureFirstAllowedDate;
  final String? durationLabel;

  /// Inline schedule error, e.g. a cleared past time.
  final String? errorText;

  /// Locks the schedule while a registration is in flight.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDateCardPicker(
            title: 'Arrival',
            fieldKey: const Key('visitor-arrival-date'),
            keyPrefix: 'visitor-arrival',
            icon: Icons.login_rounded,
            enabled: enabled,
            firstAllowedDate: arrivalFirstAllowedDate,
            selectedDate: arrivalDate,
            visibleMonth: arrivalMonth,
            onPreviousMonth: () => onArrivalMonthChanged(-1),
            onNextMonth: () => onArrivalMonthChanged(1),
            onDateSelected: onArrivalDateSelected,
          ),
          12.h.heightBox(),
          AppPickerField(
            fieldKey: const Key('visitor-arrival-time'),
            label: 'Arrival time',
            value: arrivalTime == null
                ? 'Select time'
                : AppTimes.format(arrivalTime!),
            icon: Icons.login_rounded,
            enabled: enabled,
            onPressed: onArrivalTimePressed,
          ),
          16.h.heightBox(),
          Divider(height: 1),
          16.h.heightBox(),
          AppDateCardPicker(
            title: 'Expected departure',
            fieldKey: const Key('visitor-departure-date'),
            keyPrefix: 'visitor-departure',
            icon: Icons.logout_rounded,
            enabled: enabled,
            selectedDate: departureDate,
            visibleMonth: departureMonth,
            firstAllowedDate: departureFirstAllowedDate,
            onPreviousMonth: () => onDepartureMonthChanged(-1),
            onNextMonth: () => onDepartureMonthChanged(1),
            onDateSelected: onDepartureDateSelected,
          ),
          12.h.heightBox(),
          AppPickerField(
            fieldKey: const Key('visitor-departure-time'),
            label: 'Departure time',
            value: departureTime == null
                ? 'Select time'
                : AppTimes.format(departureTime!),
            icon: Icons.logout_rounded,
            enabled: enabled,
            onPressed: onDepartureTimePressed,
          ),
          if (errorText != null) ...[
            10.h.heightBox(),
            Text(
              errorText!,
              key: const Key('visitor-schedule-error'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (durationLabel != null && durationLabel!.isNotEmpty) ...[
            12.h.heightBox(),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: tokens.brandTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.brandSoft),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timelapse_rounded,
                    size: 16,
                    color: tokens.brand,
                  ),
                  8.w.widthBox(),
                  Expanded(
                    child: Text(
                      'Visit duration',
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    durationLabel!,
                    style: TextStyle(
                      color: tokens.brand,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Has-vehicle toggle and the conditional vehicle fields.
class VisitorVehicleFields extends StatelessWidget {
  const VisitorVehicleFields({
    required this.hasVehicle,
    required this.onHasVehicleChanged,
    required this.plateController,
    required this.brandController,
    required this.modelController,
    required this.colorController,
    this.enabled = true,
    super.key,
  });

  final bool hasVehicle;
  final ValueChanged<bool> onHasVehicleChanged;
  final TextEditingController plateController;
  final TextEditingController brandController;
  final TextEditingController modelController;
  final TextEditingController colorController;

  /// Locks the toggle and fields while a registration is in flight.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tokens.brandTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.directions_car_outlined,
                  size: 20,
                  color: tokens.brand,
                ),
              ),
              10.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Visitor vehicle',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.sp,
                      ),
                    ),
                    2.h.heightBox(),
                    Text(
                      hasVehicle
                          ? 'Parking can be requested with the visit.'
                          : 'Toggle on when the visitor arrives by car.',
                      style: TextStyle(
                        color: tokens.muted,
                        fontSize: 11.sp,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                key: const Key('visitor-has-vehicle'),
                value: hasVehicle,
                onChanged: enabled ? onHasVehicleChanged : null,
              ),
            ],
          ),
          if (hasVehicle) ...[
            12.h.heightBox(),
            Divider(height: 1),
            14.h.heightBox(),
            AppTextField(
              fieldKey: const Key('visitor-plate-field'),
              label: 'License plate',
              controller: plateController,
              hint: 'ABC-1234',
              icon: Icons.pin_outlined,
              enabled: enabled,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: const [UpperCaseTextFormatter()],
            ),
            AppSpacing.fieldGap.heightBox(),
            AppTextField(
              fieldKey: const Key('visitor-vehicle-brand-field'),
              label: 'Brand (optional)',
              controller: brandController,
              hint: 'Toyota',
              icon: Icons.factory_outlined,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
            ),
            AppSpacing.fieldGap.heightBox(),
            AppTextField(
              fieldKey: const Key('visitor-vehicle-model-field'),
              label: 'Model (optional)',
              controller: modelController,
              hint: 'Prius',
              icon: Icons.directions_car_filled_outlined,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
            ),
            AppSpacing.fieldGap.heightBox(),
            AppTextField(
              fieldKey: const Key('visitor-vehicle-color-field'),
              label: 'Colour (optional)',
              controller: colorController,
              hint: 'Black',
              icon: Icons.palette_outlined,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
            ),
          ],
        ],
      ),
    );
  }
}
