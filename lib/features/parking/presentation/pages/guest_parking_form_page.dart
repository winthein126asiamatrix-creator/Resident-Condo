import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/app_timezone.dart';
import '../../../../core/utils/text_input_formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_segmented_control.dart';
import '../../domain/entities/parking_vehicle_type.dart';
import '../../domain/entities/parking_visitor.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../widgets/parking_date_card_picker.dart';

/// Guest Vehicle Parking visitor registration form.
///
/// Submits `POST /parking/visitors`. With a vehicle the backend also creates
/// an *unassigned* parking request: this screen never claims a slot was
/// assigned. Slot selection waits for the separate Available Spots API.
class GuestParkingFormPage extends StatefulWidget {
  const GuestParkingFormPage({super.key});

  @override
  State<GuestParkingFormPage> createState() => _GuestParkingFormPageState();
}

class _GuestParkingFormPageState extends State<GuestParkingFormPage> {
  final ParkingController controller = Get.find<ParkingController>();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _visitorNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _vehicleMakeController = TextEditingController();
  final TextEditingController _vehicleColourController =
      TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  DateTime? _arrivalDate;
  TimeOfDay? _arrivalTime;
  DateTime? _departureDate;
  TimeOfDay? _departureTime;

  DateTime _arrivalMonth = DateTime.now();
  DateTime _departureMonth = DateTime.now();

  bool _hasVehicle = true;

  ParkingVehicleType? _selectedVehicleType;

  String? _error;

  /// The timezone used to read picked wall-clock values as absolute instants.
  ///
  /// TODO(backend): replace with the condo timezone once the backend contract
  /// defines it.
  static const String _timeZone = 'UTC';

  @override
  void initState() {
    super.initState();
    // Reference data for the vehicle type dropdown; the controller reuses an
    // in-flight request and never refetches once loaded.
    controller.loadVehicleTypes();
  }

  @override
  void dispose() {
    _visitorNameController.dispose();
    _phoneController.dispose();
    _vehicleMakeController.dispose();
    _vehicleColourController.dispose();
    _plateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Schedule state
  // ------------------------------------------------------------------

  DateTime? get _arrivalInstant {
    if (_arrivalDate == null || _arrivalTime == null) return null;
    return _instantFor(date: _arrivalDate!, time: _arrivalTime!);
  }

  DateTime? get _departureInstant {
    if (_departureDate == null || _departureTime == null) return null;
    return _instantFor(date: _departureDate!, time: _departureTime!);
  }

  DateTime _instantFor({required DateTime date, required TimeOfDay time}) {
    return AppTimezone.toUtcDateTime(
      date: _wireDate(date),
      time:
          '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}',
      timeZone: _timeZone,
    );
  }

  static String _wireDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  // ------------------------------------------------------------------
  // Validation
  // ------------------------------------------------------------------

  String? _validate() {
    if (_visitorNameController.text.trim().isEmpty) {
      return 'Visitor name is required.';
    }
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (arrival == null || departure == null) {
      return 'Select arrival and expected departure date and time.';
    }
    if (!departure.isAfter(arrival)) {
      return 'Expected departure must be after arrival.';
    }
    final maxVisitHours = controller.maxVisitHours;
    if (maxVisitHours != null &&
        departure.difference(arrival) > Duration(hours: maxVisitHours)) {
      return 'The visit cannot exceed $maxVisitHours hours.';
    }
    if (_hasVehicle && _plateController.text.trim().isEmpty) {
      return 'License plate is required when a vehicle is registered.';
    }
    if (_hasVehicle &&
        controller.vehicleTypes.isNotEmpty &&
        _selectedVehicleType == null) {
      return 'Select a vehicle type.';
    }
    if (_noteController.text.length >
        VisitorRegistrationRequest.maxNoteLength) {
      return 'The note cannot exceed '
          '${VisitorRegistrationRequest.maxNoteLength} characters.';
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Date cards and time pickers
  // ------------------------------------------------------------------

  static final DateTime _firstSelectableMonth = DateTime(2000, 1);
  static final DateTime _lastSelectableMonth = DateTime(2100, 12);

  void _shiftArrivalMonth(int delta) {
    final next = DateTime(_arrivalMonth.year, _arrivalMonth.month + delta);
    if (next.isBefore(_firstSelectableMonth) ||
        next.isAfter(_lastSelectableMonth)) {
      return;
    }
    setState(() => _arrivalMonth = next);
  }

  void _shiftDepartureMonth(int delta) {
    final next = DateTime(_departureMonth.year, _departureMonth.month + delta);
    if (next.isBefore(_firstSelectableMonth) ||
        next.isAfter(_lastSelectableMonth)) {
      return;
    }
    setState(() => _departureMonth = next);
  }

  void _selectArrivalDate(DateTime date) {
    setState(() {
      _arrivalDate = date;
      _arrivalMonth = DateTime(date.year, date.month);
      // The departure value is preserved: an earlier departure is shown with
      // the inline validation error rather than silently cleared.
    });
  }

  void _selectDepartureDate(DateTime date) {
    setState(() {
      _departureDate = date;
      _departureMonth = DateTime(date.year, date.month);
    });
  }

  Future<void> _pickArrivalTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          _arrivalTime ??
          TimeOfDay.fromDateTime(AppTimes.nextFullHour(DateTime.now())),
      helpText: 'Select arrival time',
      builder: _pickerThemeBuilder,
    );
    if (picked == null) return;
    setState(() => _arrivalTime = picked);
  }

  Future<void> _pickDepartureTime() async {
    final arrival =
        _arrivalTime ??
        TimeOfDay.fromDateTime(AppTimes.nextFullHour(DateTime.now()));
    final picked = await showTimePicker(
      context: context,
      // Default only: departure is not restricted to a fixed interval.
      initialTime: _departureTime ?? AppTimes.addHours(arrival, 2),
      helpText: 'Select expected departure time',
      builder: _pickerThemeBuilder,
    );
    if (picked == null) return;
    setState(() => _departureTime = picked);
  }

  /// Scopes the branded time-picker styling to the Guest Parking form only.
  Widget _pickerThemeBuilder(BuildContext context, Widget? child) {
    final tokens = AppThemeTokens.of(context);
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        timePickerTheme: TimePickerThemeData(
          backgroundColor: tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          hourMinuteColor: tokens.surfaceMuted,
          hourMinuteTextColor: tokens.ink,
          dialHandColor: tokens.brand,
          dialBackgroundColor: tokens.surfaceMuted,
          entryModeIconColor: tokens.mutedStrong,
          helpTextStyle: TextStyle(
            color: tokens.mutedStrong,
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
          ),
          cancelButtonStyle: TextButton.styleFrom(
            foregroundColor: tokens.mutedStrong,
          ),
          confirmButtonStyle: TextButton.styleFrom(
            foregroundColor: tokens.brand,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final canSubmit =
        _validate() == null && !controller.isRegisteringVisitor.value;
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Guest vehicle parking',
        subtitle: 'Register a visitor for your unit',
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        // Reactive so the vehicle-type catalogue, duration limit and submit
        // state update when the controller changes.
        child: Obx(
          () => ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              GuestFormSectionHeader(
                icon: Icons.person_outline_rounded,
                title: 'Visitor information',
              ),
              12.h.heightBox(),
              AppTextField(
                fieldKey: const Key('guest-visitor-name'),
                label: 'Visitor / Driver Name',
                controller: _visitorNameController,
                textCapitalization: TextCapitalization.words,
                hint: 'Enter name',
                icon: Icons.person_outline_rounded,
                onChanged: (_) => setState(() {}),
                validator: _requiredValidator('Visitor name is required.'),
              ),
              AppSpacing.fieldGap.heightBox(),
              AppTextField(
                fieldKey: const Key('guest-phone'),
                label: 'Phone Number ${'optionalLabel'.tr}',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                hint: "Enter phone number",
                icon: Icons.phone_outlined,
              ),
              AppSpacing.fieldGap.heightBox(),
              AppTextField(
                fieldKey: const Key('guest-note'),
                label: 'Note ${'optionalLabel'.tr}',
                controller: _noteController,
                maxLines: 3,
                minLines: 2,
                maxLength: VisitorRegistrationRequest.maxNoteLength,
                hint: 'Family visit, special needs…',
                icon: Icons.notes_rounded,
                onChanged: (_) => setState(() {}),
              ),
              AppSpacing.sectionGap.heightBox(),
              GuestFormSectionHeader(
                icon: Icons.directions_car_outlined,
                title: 'Vehicle information',
              ),
              12.h.heightBox(),
              AppSegmentedControl<bool>(
                segments: const {true: 'With vehicle', false: 'No vehicle'},
                value: _hasVehicle,
                optionKey: (value) => 'guest-has-vehicle-$value',
                onChanged: (value) => setState(() => _hasVehicle = value),
              ),
              if (_hasVehicle) ...[
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('guest-vehicle-make'),
                  label: 'Vehicle Make',
                  hint: 'Enter vehicle make',
                  controller: _vehicleMakeController,
                  icon: Icons.directions_car_outlined,
                ),
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('guest-vehicle-colour'),
                  label: 'Vehicle Colour ${'optionalLabel'.tr}',
                  hint: 'Enter vehicle colour',
                  controller: _vehicleColourController,
                  icon: Icons.colorize_outlined,
                ),
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('guest-plate'),
                  label: 'License Plate',
                  controller: _plateController,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [UpperCaseTextFormatter()],
                  hint: 'Enter license plate',
                  icon: Icons.confirmation_number_outlined,
                  onChanged: (_) => setState(() {}),
                  validator: _requiredValidator('License plate is required.'),
                ),
                AppSpacing.fieldGap.heightBox(),
                _buildVehicleTypeField(),
              ],
              AppSpacing.sectionGap.heightBox(),
              GuestFormSectionHeader(
                icon: Icons.schedule_rounded,
                title: 'Parking schedule',
                caption: 'Arrival and expected departure are required.',
              ),
              12.h.heightBox(),
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ParkingDateCardPicker(
                      title: 'Arrival',
                      fieldKey: const Key('guest-arrival-date'),
                      keyPrefix: 'guest-arrival',
                      selectedDate: _arrivalDate,
                      visibleMonth: _arrivalMonth,
                      onPreviousMonth: () => _shiftArrivalMonth(-1),
                      onNextMonth: () => _shiftArrivalMonth(1),
                      onDateSelected: _selectArrivalDate,
                    ),
                    12.h.heightBox(),
                    AppPickerField(
                      fieldKey: const Key('guest-arrival-time'),
                      label: 'Arrival Time',
                      value: _arrivalTime == null
                          ? 'Select time'
                          : AppTimes.format(_arrivalTime!),
                      icon: Icons.login_rounded,
                      onPressed: _pickArrivalTime,
                    ),
                    16.h.heightBox(),
                    Divider(height: 1),
                    16.h.heightBox(),
                    ParkingDateCardPicker(
                      title: 'Expected departure',
                      fieldKey: const Key('guest-departure-date'),
                      keyPrefix: 'guest-departure',
                      selectedDate: _departureDate,
                      visibleMonth: _departureMonth,
                      // Earlier dates stay visible but cannot be selected.
                      firstAllowedDate: _arrivalDate,
                      onPreviousMonth: () => _shiftDepartureMonth(-1),
                      onNextMonth: () => _shiftDepartureMonth(1),
                      onDateSelected: _selectDepartureDate,
                    ),
                    12.h.heightBox(),
                    AppPickerField(
                      fieldKey: const Key('guest-departure-time'),
                      label: 'Departure Time',
                      value: _departureTime == null
                          ? 'Select time'
                          : AppTimes.format(_departureTime!),
                      icon: Icons.logout_rounded,
                      onPressed: _pickDepartureTime,
                    ),
                    12.h.heightBox(),
                    _buildDurationPreview(tokens),
                  ],
                ),
              ),
              if (_error != null) ...[
                AppSpacing.fieldGap.heightBox(),
                Text(
                  _error!,
                  key: const Key('guest-form-error'),
                  style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
                ),
              ],
              AppSpacing.sectionGap.heightBox(),
              AppPrimaryAction(
                key: const Key('guest-parking-submit'),
                onPressed: canSubmit ? _submit : null,
                isLoading: controller.isRegisteringVisitor.value,
                label: 'Register visitor',
                icon: Icons.person_add_alt_1_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVehicleTypeField() {
    final tokens = AppThemeTokens.of(context);
    if (controller.isVehicleTypesLoading.value &&
        controller.vehicleTypes.isEmpty) {
      return Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          8.w.widthBox(),
          Expanded(
            child: Text(
              'Loading vehicle types…',
              style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
            ),
          ),
        ],
      );
    }
    final error = controller.vehicleTypesError.value;
    if (error != null && controller.vehicleTypes.isEmpty) {
      return Row(
        children: [
          Expanded(
            child: Text(
              error,
              style: TextStyle(color: AppPalette.danger, fontSize: 11.5.sp),
            ),
          ),
          TextButton(
            onPressed: () => controller.loadVehicleTypes(force: true),
            child: const Text('Retry'),
          ),
        ],
      );
    }
    if (controller.vehicleTypes.isEmpty) {
      return Text(
        'No vehicle types are available.',
        style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
      );
    }
    final selected = _selectedVehicleType;
    final description = selected == null
        ? ''
        : _vehicleTypeDescription(selected.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSelectField<ParkingVehicleType?>(
          // Recreated on selection so the form field shows the new value.
          key: ValueKey('vehicle-type-${selected?.id ?? 'none'}'),
          fieldKey: const Key('guest-vehicle-type'),
          label: 'vehicleType'.tr,
          value: selected,
          hint: 'Select type',
          items: controller.vehicleTypes,
          itemBuilder: (item) {
            if (item == null) return '';
            return item.name.isEmpty ? item.code.toUpperCase() : item.name;
          },
          onChanged: (item) => setState(() => _selectedVehicleType = item),
          validator: (_) {
            // Required only while the catalogue is available: a failed
            // reference request must not block visitor registration.
            if (controller.vehicleTypes.isNotEmpty && selected == null) {
              return 'Select a vehicle type.';
            }
            return null;
          },
        ),
        if (description.isNotEmpty) ...[
          4.h.heightBox(),
          Text(
            description,
            style: TextStyle(
              color: tokens.muted,
              fontSize: 10.5.sp,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }

  String _vehicleTypeDescription(String code) {
    switch (code) {
      case 'sedan':
        return 'vehicleTypeSedanDescription'.tr;
      case 'suv':
        return 'vehicleTypeSuvDescription'.tr;
      case 'hatchback':
        return 'vehicleTypeHatchbackDescription'.tr;
      case 'coupe':
        return 'vehicleTypeCoupeDescription'.tr;
      case 'wagon':
        return 'vehicleTypeWagonDescription'.tr;
      case 'convertible':
        return 'vehicleTypeConvertibleDescription'.tr;
      default:
        return '';
    }
  }

  Widget _buildDurationPreview(AppThemeTokens tokens) {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (arrival == null || departure == null) {
      return Row(
        children: [
          Icon(Icons.timer_outlined, size: 16, color: tokens.muted),
          8.w.widthBox(),
          Expanded(
            child: Text(
              'Select arrival and departure to see the duration.',
              style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
            ),
          ),
        ],
      );
    }
    if (!departure.isAfter(arrival)) {
      return Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 16, color: AppPalette.danger),
          8.w.widthBox(),
          Expanded(
            child: Text(
              'Expected departure must be after arrival.',
              key: const Key('guest-schedule-error'),
              style: TextStyle(
                color: AppPalette.danger,
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }
    final maxVisitHours = controller.maxVisitHours;
    final duration = departure.difference(arrival);
    final exceedsMax =
        maxVisitHours != null && duration > Duration(hours: maxVisitHours);
    return Row(
      children: [
        Icon(
          exceedsMax ? Icons.error_outline_rounded : Icons.timer_outlined,
          size: 16,
          color: exceedsMax ? AppPalette.danger : tokens.brand,
        ),
        8.w.widthBox(),
        Expanded(
          child: Text(
            exceedsMax
                ? 'The visit cannot exceed $maxVisitHours hours.'
                : 'Duration',
            style: TextStyle(
              color: exceedsMax ? AppPalette.danger : tokens.mutedStrong,
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          formatParkingDuration(duration),
          key: const Key('guest-duration-value'),
          style: TextStyle(
            color: exceedsMax ? AppPalette.danger : tokens.brand,
            fontSize: 13.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  String? Function(String?) _requiredValidator(String message) {
    return (value) {
      if (value == null || value.trim().isEmpty) {
        return message;
      }
      return null;
    };
  }

  // ------------------------------------------------------------------
  // Submission
  // ------------------------------------------------------------------

  Future<void> _submit() async {
    _formKey.currentState?.validate();
    final validationError = _validate();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() => _error = null);
    final registration = VisitorRegistrationRequest(
      name: _visitorNameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      visitFrom: _arrivalInstant!,
      visitTo: _departureInstant!,
      hasVehicle: _hasVehicle,
      plateNumber: _hasVehicle ? _plateController.text.trim() : null,
      vehicleBrand: _hasVehicle ? _vehicleMakeController.text.trim() : null,
      vehicleColor: _hasVehicle ? _vehicleColourController.text.trim() : null,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
    );
    final response = await controller.registerVisitor(registration);
    if (!mounted) return;
    if (response == null) {
      setState(
        () => _error =
            controller.visitorRegistrationError.value ??
            'Unable to register the visitor.',
      );
      return;
    }
    await showVisitorRegistrationConfirmedSheet(
      context,
      response: response,
      registration: registration,
    );
  }
}
