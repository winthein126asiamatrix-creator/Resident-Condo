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
import '../../../../core/utils/text_input_formatters.dart';
import '../../../../core/utils/visit_schedule_rules.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_segmented_control.dart';
import '../../../visitors/presentation/controllers/parking_visitor_controller.dart';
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
  const GuestParkingFormPage({this.now, super.key});

  /// Injectable clock for deterministic tests; defaults to [DateTime.now].
  final DateTime Function()? now;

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

  late DateTime _arrivalMonth;
  late DateTime _departureMonth;

  /// Optional slot chosen for this registration, from dates-mode availability.
  int? _selectedFormSlotId;
  Timer? _slotDebounce;

  String? _error;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  DateTime get _today => VisitScheduleRules.todayInCondo(_now);

  @override
  void initState() {
    super.initState();
    // Same date normalization as Visitor Registration: today in the condo
    // timezone, with the month headers following the selected dates. Times
    // stay unselected so the resident still chooses the arrival window.
    _arrivalDate = _today;
    _departureDate = _today;
    _arrivalMonth = DateTime(_arrivalDate!.year, _arrivalDate!.month);
    _departureMonth = DateTime(_departureDate!.year, _departureDate!.month);
    // Directly-opened form needs the backend's max visit duration.
    controller.ensureMyParkingLoaded();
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

  DateTime? get _arrivalInstant =>
      VisitScheduleRules.toUtc(_arrivalDate, _arrivalTime);

  DateTime? get _departureInstant =>
      VisitScheduleRules.toUtc(_departureDate, _departureTime);

  // ------------------------------------------------------------------
  // Validation
  // ------------------------------------------------------------------

  String? _validate() {
    if (_visitorNameController.text.trim().isEmpty) {
      return 'Visitor name is required.';
    }
    final arrivalError = VisitScheduleRules.validateArrival(
      date: _arrivalDate,
      time: _arrivalTime,
      now: _now,
    );
    if (arrivalError != null) return arrivalError;
    final departureError = VisitScheduleRules.validateDeparture(
      arrivalDate: _arrivalDate,
      arrivalTime: _arrivalTime,
      departureDate: _departureDate,
      departureTime: _departureTime,
      now: _now,
    );
    if (departureError != null) return departureError;
    final arrival = _arrivalInstant!;
    final departure = _departureInstant!;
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

  String? get _departureValidationError =>
      VisitScheduleRules.validateDeparture(
        arrivalDate: _arrivalDate,
        arrivalTime: _arrivalTime,
        departureDate: _departureDate,
        departureTime: _departureTime,
        now: _now,
      );

  /// Clears a departure that is no longer valid after the arrival changed.
  void _clearInvalidDeparture() {
    if (_departureDate == null && _departureTime == null) return;
    final error = _departureValidationError;
    if (error == null) return;
    _departureDate = null;
    _departureTime = null;
    _error = error;
  }

  TimeOfDay _earliestArrivalTime() {
    final next = AppTimes.nextFullHour(VisitScheduleRules.nowInCondo(_now));
    return TimeOfDay(hour: next.hour, minute: next.minute);
  }

  TimeOfDay _earliestDepartureTime() {
    final arrival = VisitScheduleRules.wallClock(_arrivalDate, _arrivalTime);
    final now = VisitScheduleRules.nowInCondo(_now);
    final base = arrival != null && arrival.isAfter(now) ? arrival : now;
    final next = base.add(const Duration(hours: 1));
    return TimeOfDay(hour: next.hour, minute: next.minute);
  }

  void _selectArrivalDate(DateTime date) {
    setState(() {
      _arrivalDate = date;
      _arrivalMonth = DateTime(date.year, date.month);
      final arrivalError = VisitScheduleRules.validateArrival(
        date: date,
        time: _arrivalTime,
        now: _now,
      );
      if (_arrivalTime != null && arrivalError != null) {
        _arrivalTime = null;
        _error = arrivalError;
      } else {
        _error = null;
      }
      _clearInvalidDeparture();
    });
    _onScheduleChanged();
  }

  void _selectDepartureDate(DateTime date) {
    setState(() {
      _departureDate = date;
      _departureMonth = DateTime(date.year, date.month);
      final error = _departureValidationError;
      if (error != null && _departureTime != null) {
        _departureTime = null;
        _error = error;
      } else {
        _error = null;
      }
    });
    _onScheduleChanged();
  }

  Future<void> _pickArrivalTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrivalTime ?? _earliestArrivalTime(),
      helpText: 'Select arrival time',
      builder: _pickerThemeBuilder,
    );
    if (picked == null || !mounted) return;
    final error = VisitScheduleRules.validateArrival(
      date: _arrivalDate,
      time: picked,
      now: _now,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _arrivalTime = picked;
      _error = null;
      _clearInvalidDeparture();
    });
    _onScheduleChanged();
  }

  Future<void> _pickDepartureTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _departureTime ?? _earliestDepartureTime(),
      helpText: 'Select expected departure time',
      builder: _pickerThemeBuilder,
    );
    if (picked == null || !mounted) return;
    final error = VisitScheduleRules.validateDeparture(
      arrivalDate: _arrivalDate,
      arrivalTime: _arrivalTime,
      departureDate: _departureDate,
      departureTime: picked,
      now: _now,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _departureTime = picked;
      _error = null;
    });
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
              8,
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
              10.h.heightBox(),
              AppTextField(
                fieldKey: const Key('guest-phone'),
                label: 'Phone Number ${'optionalLabel'.tr}',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                hint: "Enter phone number",
                icon: Icons.phone_outlined,
              ),
              14.h.heightBox(),
              GuestFormSectionHeader(
                icon: Icons.schedule_rounded,
                title: 'Parking schedule',
                caption: 'Arrival and expected departure are required.',
              ),
              8.h.heightBox(),
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppDateCardPicker(
                      title: 'Arrival',
                      fieldKey: const Key('guest-arrival-date'),
                      keyPrefix: 'guest-arrival',
                      icon: Icons.login_rounded,
                      enabled: !controller.isRegisteringVisitor.value,
                      firstAllowedDate: _today,
                      selectedDate: _arrivalDate,
                      visibleMonth: _arrivalMonth,
                      onPreviousMonth: () => _shiftArrivalMonth(-1),
                      onNextMonth: () => _shiftArrivalMonth(1),
                      onDateSelected: _selectArrivalDate,
                    ),
                    8.h.heightBox(),
                    AppPickerField(
                      fieldKey: const Key('guest-arrival-time'),
                      label: 'Arrival Time',
                      value: _arrivalTime == null
                          ? 'Select time'
                          : AppTimes.format(_arrivalTime!),
                      icon: Icons.login_rounded,
                      enabled: !controller.isRegisteringVisitor.value,
                      onPressed: _pickArrivalTime,
                    ),
                    10.h.heightBox(),
                    Divider(height: 1),
                    10.h.heightBox(),
                    AppDateCardPicker(
                      title: 'Expected departure',
                      fieldKey: const Key('guest-departure-date'),
                      keyPrefix: 'guest-departure',
                      icon: Icons.logout_rounded,
                      enabled: !controller.isRegisteringVisitor.value,
                      selectedDate: _departureDate,
                      visibleMonth: _departureMonth,
                      // Earlier dates stay visible but cannot be selected.
                      firstAllowedDate: VisitScheduleRules.laterDate(
                        _today,
                        _arrivalDate,
                      ),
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
                      enabled: !controller.isRegisteringVisitor.value,
                      onPressed: _pickDepartureTime,
                    ),
                    12.h.heightBox(),
                    _buildDurationPreview(tokens),
                  ],
                ),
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


  Widget _scheduleErrorRow(String message, Key key) {
    return Row(
      children: [
        Icon(Icons.error_outline_rounded, size: 16, color: AppPalette.danger),
        8.w.widthBox(),
        Expanded(
          child: Text(
            message,
            key: key,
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

  Widget _buildDurationPreview(AppThemeTokens tokens) {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;

    if (_arrivalDate != null && _arrivalTime != null) {
      final arrivalError = VisitScheduleRules.validateArrival(
        date: _arrivalDate,
        time: _arrivalTime,
        now: _now,
      );
      if (arrivalError != null) {
        return _scheduleErrorRow(
          arrivalError,
          const Key('guest-arrival-error'),
        );
      }
    }

    if (_departureDate != null && _departureTime != null) {
      final departureError = VisitScheduleRules.validateDeparture(
        arrivalDate: _arrivalDate,
        arrivalTime: _arrivalTime,
        departureDate: _departureDate,
        departureTime: _departureTime,
        now: _now,
      );
      if (departureError != null) {
        return _scheduleErrorRow(
          departureError,
          const Key('guest-schedule-error'),
        );
      }
    }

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
    if (controller.isRegisteringVisitor.value) return;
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
