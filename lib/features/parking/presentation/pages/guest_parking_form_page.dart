import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_radius.dart';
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
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/guest_parking_reservation.dart';
import '../controllers/parking_controller.dart';
import '../widgets/guest_parking_form_widgets.dart';
import '../widgets/parking_date_card_picker.dart';

/// Guest Vehicle Parking registration form.
///
/// Collects visitor, vehicle and schedule information and then requires the
/// resident to explicitly pick one available guest-bookable parking spot.
///
/// Availability comes from the parking domain (spaces, reservations and
/// actual occupancy). This page never fabricates a spot state, never adds an
/// approval stage, and never performs check-in / check-out (Admin Panel only).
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

  DateTime? _arrivalDate;
  TimeOfDay? _arrivalTime;
  DateTime? _departureDate;
  TimeOfDay? _departureTime;

  /// Month currently shown by each date card selector.
  DateTime _arrivalMonth = DateTime.now();
  DateTime _departureMonth = DateTime.now();

  String? _selectedSpotId;
  List<ParkingAvailabilityEntry> _availability = [];
  bool _isLoadingAvailability = false;
  String? _availabilityError;

  Timer? _availabilityDebounce;
  int _availabilitySeq = 0;
  String? _lastLoadedRangeKey;

  String? _error;

  /// The timezone used to read picked wall-clock values as absolute instants.
  ///
  /// TODO(backend): replace with the condo timezone once the backend contract
  /// defines it.
  static const String _timeZone = 'UTC';

  static const Duration _availabilityDebounceDelay = Duration(
    milliseconds: 300,
  );

  @override
  void dispose() {
    _availabilityDebounce?.cancel();
    _visitorNameController.dispose();
    _phoneController.dispose();
    _vehicleMakeController.dispose();
    _vehicleColourController.dispose();
    _plateController.dispose();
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

  /// Both ends exist and departure is strictly after arrival.
  bool get _scheduleReady =>
      isValidParkingSchedule(_arrivalInstant, _departureInstant);

  /// Only spots management flagged as guest-bookable are relevant here.
  /// Blocked or inactive guest spots remain listed with their reason.
  List<ParkingAvailabilityEntry> get _visibleAvailability =>
      _availability.where((entry) => entry.space.isGuestBookable).toList();

  ParkingAvailabilityEntry? get _selectedEntry {
    for (final entry in _availability) {
      if (entry.space.id == _selectedSpotId) return entry;
    }
    return null;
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

  static String _rangeKey(DateTime start, DateTime end) =>
      '${start.toUtc().toIso8601String()}|${end.toUtc().toIso8601String()}';

  // ------------------------------------------------------------------
  // Validation
  // ------------------------------------------------------------------

  String? _validate() {
    if (_visitorNameController.text.trim().isEmpty) {
      return 'Visitor name is required.';
    }
    if (_phoneController.text.trim().isEmpty) {
      return 'Phone number is required.';
    }
    if (_vehicleMakeController.text.trim().isEmpty) {
      return 'Vehicle make is required.';
    }
    if (_plateController.text.trim().isEmpty) {
      return 'License plate is required.';
    }
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (arrival == null || departure == null) {
      return 'Select arrival and expected departure date and time.';
    }
    if (!departure.isAfter(arrival)) {
      return 'Expected departure must be after arrival.';
    }
    if (_selectedSpotId == null) {
      return 'Select a parking spot.';
    }
    return null;
  }

  // ------------------------------------------------------------------
  // Availability
  // ------------------------------------------------------------------

  /// Debounces availability lookups and ignores ranges that cannot be booked.
  void _scheduleAvailabilityRefresh() {
    _availabilityDebounce?.cancel();
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (!isValidParkingSchedule(arrival, departure)) {
      // Invalidate any in-flight response for the previous range.
      _availabilitySeq++;
      return;
    }
    final key = _rangeKey(arrival!, departure!);
    if (key == _lastLoadedRangeKey) return;
    _availabilityDebounce = Timer(_availabilityDebounceDelay, () {
      unawaited(_loadAvailability(arrival, departure, key));
    });
  }

  void _forceRefreshAvailability() {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (!isValidParkingSchedule(arrival, departure)) return;
    _availabilityDebounce?.cancel();
    _lastLoadedRangeKey = null;
    unawaited(
      _loadAvailability(arrival!, departure!, _rangeKey(arrival, departure)),
    );
  }

  Future<void> _loadAvailability(
    DateTime start,
    DateTime end,
    String key,
  ) async {
    final seq = ++_availabilitySeq;
    setState(() {
      _isLoadingAvailability = true;
      _availabilityError = null;
    });
    // Clears any previous error so a stale message cannot be attributed to
    // this lookup (the controller does not reset it on success).
    controller.errorMessage.value = null;
    await controller.refreshParkingAvailability(start: start, end: end);
    if (!mounted || seq != _availabilitySeq) return;
    setState(() {
      _availability = List.of(controller.parkingAvailability);
      _availabilityError = controller.errorMessage.value;
      _isLoadingAvailability = false;
      if (_availabilityError == null) {
        _lastLoadedRangeKey = key;
      }
      // A schedule change can invalidate the previous selection.
      final stillAvailable = _availability.any(
        (entry) => entry.space.id == _selectedSpotId && entry.isAvailable,
      );
      if (!stillAvailable) {
        _selectedSpotId = null;
      }
    });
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
    _scheduleAvailabilityRefresh();
  }

  void _selectDepartureDate(DateTime date) {
    setState(() {
      _departureDate = date;
      _departureMonth = DateTime(date.year, date.month);
    });
    _scheduleAvailabilityRefresh();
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
    _scheduleAvailabilityRefresh();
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
    _scheduleAvailabilityRefresh();
  }

  /// Scopes the branded picker styling to the Guest Parking form only.
  ///
  /// The global theme is untouched, so other features keep the default
  /// Material pickers.
  Widget _pickerThemeBuilder(BuildContext context, Widget? child) {
    final tokens = AppThemeTokens.of(context);
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        timePickerTheme: TimePickerThemeData(
          backgroundColor: tokens.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xxl),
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
    final canSubmit = _validate() == null && !controller.isSubmitting.value;
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Guest vehicle parking',
        subtitle: 'Instant reservation - no approval needed',
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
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
              icon: Icons.person_outline_rounded,
              onChanged: (_) => setState(() {}),
              validator: _requiredValidator('Visitor name is required.'),
            ),
            AppSpacing.fieldGap.heightBox(),
            AppTextField(
              fieldKey: const Key('guest-phone'),
              label: 'Phone Number',
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              icon: Icons.phone_outlined,
              onChanged: (_) => setState(() {}),
              validator: _requiredValidator('Phone number is required.'),
            ),
            AppSpacing.sectionGap.heightBox(),
            GuestFormSectionHeader(
              icon: Icons.directions_car_outlined,
              title: 'Vehicle information',
            ),
            12.h.heightBox(),
            AppTextField(
              fieldKey: const Key('guest-vehicle-make'),
              label: 'Vehicle Make',
              controller: _vehicleMakeController,
              icon: Icons.directions_car_outlined,
              onChanged: (_) => setState(() {}),
              validator: _requiredValidator('Vehicle make is required.'),
            ),
            AppSpacing.fieldGap.heightBox(),
            AppTextField(
              fieldKey: const Key('guest-vehicle-colour'),
              label: 'Vehicle Colour ${'optionalLabel'.tr}',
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
              icon: Icons.confirmation_number_outlined,
              onChanged: (_) => setState(() {}),
              validator: _requiredValidator('License plate is required.'),
            ),
            AppSpacing.sectionGap.heightBox(),
            GuestFormSectionHeader(
              icon: Icons.schedule_rounded,
              title: 'Parking schedule',
              caption: 'Choose arrival and expected departure.',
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
            if (_scheduleReady) ...[
              AppSpacing.sectionGap.heightBox(),
              GuestFormSectionHeader(
                icon: Icons.local_parking_rounded,
                title: 'Parking spot selection',
                caption: 'Pick one available guest bay.',
                trailing: IconButton(
                  key: const Key('guest-spot-refresh'),
                  onPressed: _forceRefreshAvailability,
                  tooltip: 'Refresh availability',
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 20,
                    color: tokens.mutedStrong,
                  ),
                ),
              ),
              10.h.heightBox(),
              _buildSpotSection(tokens),
            ],
            if (_selectedEntry != null && _scheduleReady) ...[
              AppSpacing.sectionGap.heightBox(),
              GuestReservationSummary(
                spotLabel: _selectedEntry!.space.slot,
                arrivalAt: _arrivalInstant!,
                departureAt: _departureInstant!,
              ),
            ],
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
              isLoading: controller.isSubmitting.value,
              label: 'Reserve parking',
              icon: Icons.check_circle_outlined,
            ),
          ],
        ),
      ),
    );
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
    return Row(
      children: [
        Icon(Icons.timer_outlined, size: 16, color: tokens.brand),
        8.w.widthBox(),
        Expanded(
          child: Text(
            'Duration',
            style: TextStyle(
              color: tokens.mutedStrong,
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          formatParkingDuration(departure.difference(arrival)),
          key: const Key('guest-duration-value'),
          style: TextStyle(
            color: tokens.brand,
            fontSize: 13.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildSpotSection(AppThemeTokens tokens) {
    if (_isLoadingAvailability && _availability.isEmpty) {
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
                'Checking availability…',
                style: TextStyle(color: tokens.muted, fontSize: 12.sp),
              ),
            ),
          ],
        ),
      );
    }
    if (_availabilityError != null && _availability.isEmpty) {
      return AppStateMessage(
        title: 'Unable to load parking availability',
        message: _availabilityError!,
        icon: Icons.local_parking_outlined,
        actionLabel: 'Try again',
        onAction: _forceRefreshAvailability,
      );
    }
    final visible = _visibleAvailability;
    if (visible.isEmpty) {
      return const AppStateMessage(
        title: 'No guest parking available',
        message: 'No guest-bookable parking spots are configured.',
        icon: Icons.local_parking_outlined,
      );
    }
    final anyAvailable = visible.any((entry) => entry.isAvailable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isLoadingAvailability)
          Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                8.w.widthBox(),
                Text(
                  'Updating availability…',
                  style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                ),
              ],
            ),
          ),
        if (_availabilityError != null)
          Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              _availabilityError!,
              style: TextStyle(color: AppPalette.danger, fontSize: 11.sp),
            ),
          ),
        if (!anyAvailable)
          Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'No parking available for the selected time.',
              style: TextStyle(color: tokens.muted, fontSize: 12.sp),
            ),
          ),
        for (final entry in visible)
          Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: GuestSpotCard(
              key: Key('guest-spot-${entry.space.id}'),
              entry: entry,
              selected: entry.space.id == _selectedSpotId,
              onTap: entry.isAvailable
                  ? () => setState(() => _selectedSpotId = entry.space.id)
                  : null,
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
    final arrival = _arrivalInstant!;
    final departure = _departureInstant!;
    final created = await controller.createGuestParkingReservation(
      visitorName: _visitorNameController.text.trim(),
      phone: _phoneController.text.trim(),
      vehicleMake: _vehicleMakeController.text.trim(),
      vehicleColour: _vehicleColourController.text.trim().isEmpty
          ? null
          : _vehicleColourController.text.trim(),
      licensePlate: _plateController.text.trim().toUpperCase(),
      spotId: _selectedSpotId!,
      arrivalAt: arrival,
      expectedDepartureAt: departure,
    );
    if (!mounted) return;
    if (created == null) {
      setState(
        () => _error =
            controller.errorMessage.value ??
            'Unable to create the reservation.',
      );
      // The spot may have been taken while the form was open: refresh and
      // drop a now-invalid selection.
      _lastLoadedRangeKey = null;
      await _loadAvailability(
        arrival,
        departure,
        _rangeKey(arrival, departure),
      );
      return;
    }
    await showGuestReservationConfirmedSheet(context, reservation: created);
    if (!mounted) return;
    // Return to the Parking overview after confirming, when there is a route
    // to go back to (the form can also be the first route in tests).
    final navigator = Get.key.currentState;
    if (navigator?.canPop() ?? false) {
      Get.back<void>();
    }
  }
}
