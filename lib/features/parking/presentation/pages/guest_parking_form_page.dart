import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/app_timezone.dart';
import '../../../../core/utils/text_input_formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_segmented_control.dart';
import '../../../visitors/presentation/controllers/parking_visitor_controller.dart';
import '../../domain/entities/parking_vehicle_type.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_visitor.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../../../../core/widgets/app_date_card_picker.dart';
import '../widgets/parking_slot_tile.dart';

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
  final TextEditingController _vehicleModelController = TextEditingController();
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


  ParkingVehicleType? _selectedVehicleType;

  /// Optional slot chosen for this registration, from dates-mode availability.
  int? _selectedFormSlotId;
  Timer? _slotDebounce;

  String? _error;

  /// The timezone used to read picked wall-clock values as absolute instants.
  ///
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
    _slotDebounce?.cancel();
    _visitorNameController.dispose();
    _phoneController.dispose();
    _vehicleMakeController.dispose();
    _vehicleModelController.dispose();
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
    if ( _plateController.text.trim().isEmpty) {
      return 'License plate is required when a vehicle is registered.';
    }

    if (_vehicleModelController.text.trim().isEmpty) {
      return 'Vehicle model is required when a vehicle is registered.';
    }
    if(_selectedFormSlotId==null){
      return 'Parking slot is required';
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
    _onScheduleChanged();
  }

  void _selectDepartureDate(DateTime date) {
    setState(() {
      _departureDate = date;
      _departureMonth = DateTime(date.year, date.month);
    });
    _onScheduleChanged();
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
    _onScheduleChanged();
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
    _onScheduleChanged();
  }

  /// A chosen slot stops being valid when any part of the schedule (or the
  /// vehicle toggle) changes.
  void _onScheduleChanged() {
    if (_selectedFormSlotId != null) {
      setState(() => _selectedFormSlotId = null);
    }
    _scheduleSlotLoad();
  }

  /// The dates-mode query for the current form values, or null when the
  /// optional picker should not be shown.
  SlotQuery? get _slotQuery {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if ( !isValidParkingSchedule(arrival, departure)) {
      return null;
    }
    return SlotQuery.forDates(visitFrom: arrival!, visitTo: departure!);
  }

  void _scheduleSlotLoad() {
    _slotDebounce?.cancel();
    final query = _slotQuery;
    if (query == null) return;
    _slotDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(controller.loadAvailableSlots(query, force: true));
    });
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
              // AppSegmentedControl<bool>(
              //   segments: const {true: 'With vehicle', false: 'No vehicle'},
              //   value: _hasVehicle,
              //   optionKey: (value) => 'guest-has-vehicle-$value',
              //   onChanged: (value) {
              //     setState(() {
              //       _hasVehicle = value;
              //       if (!value) _selectedFormSlotId = null;
              //     });
              //     _onScheduleChanged();
              //   },
              // ),
             // if (_hasVehicle) ...[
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
                  fieldKey: const Key('guest-vehicle-model'),
                  label: 'Vehicle Model',
                  hint: 'e.g. Toyota Prius',
                  controller: _vehicleModelController,
                  textCapitalization: TextCapitalization.words,
                  icon: Icons.directions_car_filled_outlined,
                  onChanged: (_) => setState(() {}),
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
                ),
                AppSpacing.fieldGap.heightBox(),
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
                    AppDateCardPicker(
                      title: 'Arrival',
                      fieldKey: const Key('guest-arrival-date'),
                      keyPrefix: 'guest-arrival',
                      icon: Icons.login_rounded,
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
                    AppDateCardPicker(
                      title: 'Expected departure',
                      fieldKey: const Key('guest-departure-date'),
                      keyPrefix: 'guest-departure',
                      icon: Icons.logout_rounded,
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
              if (_slotQuery != null) ...[
                AppSpacing.sectionGap.heightBox(),
                GuestFormSectionHeader(
                  icon: Icons.local_parking_rounded,
                  title: 'Parking slot ${'optionalLabel'.tr}',
                  caption: 'Pick a free slot now, or leave it to management.',
                ),
                10.h.heightBox(),
                _buildSlotPicker(),
              ],
             // ],
             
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

  Widget _buildSlotPicker() {
    final tokens = AppThemeTokens.of(context);
    return Obx(() {
      final slots = controller.availableSlots;
      final loading = controller.isAvailableSlotsLoading.value;
      final error = controller.availableSlotsError.value;
      if (loading && slots.isEmpty) {
        return AppCard(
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
      }
      if (error != null && slots.isEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              error,
              style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
            ),
            4.h.heightBox(),
            TextButton(
              onPressed: () {
                final query = _slotQuery;
                if (query != null) {
                  controller.loadAvailableSlots(query, force: true);
                }
              },
              child: const Text('Try again'),
            ),
          ],
        );
      }
      if (slots.isEmpty) {
        return Text(
          'No visitor slots are free for this schedule.',
          style: TextStyle(color: tokens.muted, fontSize: 12.sp),
        );
      }
      return Column(
        children: [
          for (final slot in slots)
            Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: ParkingSlotTile(
                slot: slot,
                selected: _selectedFormSlotId == slot.id,
                onTap: () => setState(() {
                  // Tapping the selected slot clears the optional choice.
                  _selectedFormSlotId = _selectedFormSlotId == slot.id
                      ? null
                      : slot.id;
                }),
              ),
            ),
          if (controller.hasMoreAvailableSlots)
            TextButton(
              onPressed: loading
                  ? null
                  : controller.loadMoreAvailableSlots,
              child: const Text('Load more slots'),
            ),
        ],
      );
    });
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
      hasVehicle: true,
      plateNumber:  _plateController.text.trim(),
      vehicleBrand:  _vehicleMakeController.text.trim(),
      vehicleModel:  _vehicleModelController.text.trim(),
      vehicleColor:  _vehicleColourController.text.trim(),
      vehicleTypeCode:  _selectedVehicleType?.code,
      slotId:  _selectedFormSlotId,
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
      if (controller.visitorRegistrationSlotConflict.value) {
        // The backend rolled the registration back because the slot was taken
        // or ineligible: keep the inputs, drop the bad selection and refresh.
        final query = _slotQuery;
        setState(() => _selectedFormSlotId = null);
        if (query != null) {
          await controller.loadAvailableSlots(query, force: true);
        }
      }
      return;
    }
    final nextAction = await showVisitorRegistrationConfirmedSheet(
      context,
      response: response,
      registration: registration,
    );
    if (!mounted || nextAction == null) return;
    final visitorId = response.visitor.id;
    if (visitorId == null) return;
    switch (nextAction) {
      case VisitorRegistrationNextAction.viewVisitor:
        Get.offNamed(AppRoutes.parkingVisitorDetail, arguments: visitorId);
      case VisitorRegistrationNextAction.downloadPass:
        await _downloadVisitorPass(visitorId);
    }
  }

  Future<void> _downloadVisitorPass(int visitorId) async {
    final visitorController = Get.find<ParkingVisitorController>();
    final saved = await visitorController.downloadVisitorPass(visitorId);
    if (!mounted) return;
    showAppFeedback(
      context,
      title: saved == null ? 'Unable to download pass' : 'Visitor pass saved',
      message: saved == null
          ? (visitorController.visitorPassError.value ?? 'Please try again.')
          : 'Saved ${saved.fileName} to ${saved.location}.',
      isError: saved == null,
    );
    Get.back();
  }
}
