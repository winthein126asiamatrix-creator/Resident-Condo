import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/models/visitor_parking_slot.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/utils/visit_schedule_rules.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../domain/entities/visitor_display_status.dart';
import '../../domain/entities/visitor_registration.dart';
import '../controllers/parking_visitor_controller.dart';
import '../widgets/visitor_form_fields.dart';
import '../widgets/visitor_slot_picker.dart';

/// Registers a visitor through `POST /parking/visitors`.
///
/// The parking request is created by the backend when a vehicle is declared;
/// this page never claims a slot was assigned and never opens the Parking flow.
class RegisterVisitorPage extends StatefulWidget {
  const RegisterVisitorPage({this.now, super.key});

  /// Injectable clock for deterministic tests; defaults to [DateTime.now].
  final DateTime Function()? now;

  @override
  State<RegisterVisitorPage> createState() => _RegisterVisitorPageState();
}

class _RegisterVisitorPageState extends State<RegisterVisitorPage> {
  final ParkingVisitorController controller =
      Get.find<ParkingVisitorController>();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  late DateTime _arrivalDate;
  TimeOfDay? _arrivalTime;
  DateTime? _departureDate;
  TimeOfDay? _departureTime;
  late DateTime _arrivalMonth;
  late DateTime _departureMonth;

  bool _hasVehicle = false;
  String? _error;
  String? _scheduleError;
  Timer? _slotDebounce;

  DateTime get _now => widget.now?.call() ?? DateTime.now();

  DateTime get _today => VisitScheduleRules.todayInCondo(_now);

  /// One key per payload: identical retries reuse it, a changed form gets a
  /// new one, and a success clears it.
  String? _idempotencyKey;
  String? _idempotencySignature;

  @override
  void initState() {
    super.initState();
    final first = AppTimes.nextFullHour(
      VisitScheduleRules.nowInCondo(_now),
    );
    _arrivalDate = DateTime(first.year, first.month, first.day);
    final arrivalTime = TimeOfDay.fromDateTime(first);
    _arrivalTime = arrivalTime;
    final departureTime = AppTimes.addHours(arrivalTime, 2);
    final departureDate = AppTimes.rollsOver(arrivalTime, departureTime)
        ? _arrivalDate.add(const Duration(days: 1))
        : _arrivalDate;
    _departureDate = departureDate;
    _departureTime = departureTime;
    _arrivalMonth = DateTime(_arrivalDate.year, _arrivalDate.month);
    _departureMonth = DateTime(departureDate.year, departureDate.month);
  }

  @override
  void dispose() {
    _slotDebounce?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _plateController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _colorController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Schedule
  // ------------------------------------------------------------------

  DateTime? get _arrivalInstant =>
      VisitScheduleRules.toUtc(_arrivalDate, _arrivalTime);

  DateTime? get _departureInstant =>
      VisitScheduleRules.toUtc(_departureDate, _departureTime);

  String? get _durationLabel {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (arrival == null || departure == null || !departure.isAfter(arrival)) {
      return null;
    }
    return _formatDuration(departure.difference(arrival));
  }

  static String _formatDuration(Duration duration) {
    final days = duration.inDays;
    final hours = duration.inHours % 24;
    final minutes = duration.inMinutes % 60;
    final parts = <String>[
      if (days > 0) '$days d',
      if (hours > 0) '$hours h',
      if (days == 0 && minutes > 0) '$minutes min',
    ];
    return parts.isEmpty ? '0 min' : parts.join(' ');
  }

  /// Dates-mode availability query for the current visit window.
  SlotQuery? get _slotQuery {
    final arrival = _arrivalInstant;
    final departure = _departureInstant;
    if (arrival == null ||
        departure == null ||
        !departure.isAfter(arrival)) {
      return null;
    }
    return SlotQuery.forDates(visitFrom: arrival, visitTo: departure);
  }

  /// A schedule or vehicle change invalidates the selection and reloads the
  /// availability for the new window.
  void _onSlotInputsChanged() {
    controller.selectSlot(null);
    _slotDebounce?.cancel();
    final query = _hasVehicle ? _slotQuery : null;
    if (query == null) {
      controller.clearAvailableSlots();
      return;
    }
    _slotDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(controller.loadAvailableSlots(query, force: true));
    });
  }

  void _shiftArrivalMonth(int delta) {
    setState(() {
      _arrivalMonth = DateTime(_arrivalMonth.year, _arrivalMonth.month + delta);
    });
  }

  void _shiftDepartureMonth(int delta) {
    setState(() {
      _departureMonth = DateTime(
        _departureMonth.year,
        _departureMonth.month + delta,
      );
    });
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
    _scheduleError = error;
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
        _scheduleError = arrivalError;
      } else {
        _scheduleError = null;
      }
      _clearInvalidDeparture();
    });
    _onSlotInputsChanged();
  }

  void _selectDepartureDate(DateTime date) {
    setState(() {
      _departureDate = date;
      _departureMonth = DateTime(date.year, date.month);
      final error = _departureValidationError;
      if (error != null && _departureTime != null) {
        _departureTime = null;
        _scheduleError = error;
      } else {
        _scheduleError = null;
      }
    });
    _onSlotInputsChanged();
  }

  Future<void> _pickArrivalTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrivalTime ?? _earliestArrivalTime(),
      helpText: 'Arrival time',
    );
    if (picked == null || !mounted) return;
    final error = VisitScheduleRules.validateArrival(
      date: _arrivalDate,
      time: picked,
      now: _now,
    );
    if (error != null) {
      setState(() => _scheduleError = error);
      return;
    }
    setState(() {
      _arrivalTime = picked;
      _scheduleError = null;
      _clearInvalidDeparture();
    });
    _onSlotInputsChanged();
  }

  Future<void> _pickDepartureTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _departureTime ?? _earliestDepartureTime(),
      helpText: 'Departure time',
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
      setState(() => _scheduleError = error);
      return;
    }
    setState(() {
      _departureTime = picked;
      _scheduleError = null;
    });
    _onSlotInputsChanged();
  }

  // ------------------------------------------------------------------
  // Validation and submission
  // ------------------------------------------------------------------

  String? _validate() {
    if (_nameController.text.trim().isEmpty) {
      return 'Visitor name is required.';
    }
    final arrivalError = VisitScheduleRules.validateArrival(
      date: _arrivalDate,
      time: _arrivalTime,
      now: _now,
    );
    if (arrivalError != null) {
      return arrivalError;
    }
    final departureError = VisitScheduleRules.validateDeparture(
      arrivalDate: _arrivalDate,
      arrivalTime: _arrivalTime,
      departureDate: _departureDate,
      departureTime: _departureTime,
      now: _now,
    );
    if (departureError != null) {
      return departureError;
    }
    if (_hasVehicle && _plateController.text.trim().isEmpty) {
      return 'License plate is required when a vehicle is registered.';
    }
    if (_hasVehicle) {
      final slotId = controller.selectedSlotId.value;
      if (slotId == null) {
        return 'Select an available parking slot.';
      }
      if (!controller.availableSlots.any((slot) => slot.id == slotId)) {
        controller.selectSlot(null);
        return 'The selected parking slot is no longer available.';
      }
    }
    if (_noteController.text.length > VisitorRegistrationRequest.maxNoteLength) {
      return 'The note cannot exceed '
          '${VisitorRegistrationRequest.maxNoteLength} characters.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (controller.isRegisteringVisitor.value) return;
    _formKey.currentState?.validate();
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() => _error = null);

    final request = VisitorRegistrationRequest(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      email: _emailController.text.trim().isEmpty
          ? null
          : _emailController.text.trim(),
      visitFrom: _arrivalInstant!,
      visitTo: _departureInstant!,
      hasVehicle: _hasVehicle,
      slotId: _hasVehicle ? controller.selectedSlotId.value : null,
      plateNumber: _hasVehicle ? _plateController.text.trim() : null,
      vehicleBrand: _hasVehicle ? _brandController.text.trim() : null,
      vehicleModel: _hasVehicle ? _modelController.text.trim() : null,
      vehicleColor: _hasVehicle ? _colorController.text.trim() : null,
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
    );

    final signature = jsonEncode(request.toJson());
    if (_idempotencyKey == null || _idempotencySignature != signature) {
      _idempotencyKey = IdempotencyKey.generate();
      _idempotencySignature = signature;
    }

    final response = await controller.registerVisitor(
      request,
      idempotencyKey: _idempotencyKey,
    );
    if (!mounted) return;
    if (response == null) {
      setState(
        () => _error =
            controller.visitorRegistrationError.value ??
            'Unable to register the visitor.',
      );
      return;
    }

    _idempotencyKey = null;
    _idempotencySignature = null;
    await _showRegistrationResult(response, requestedParking: _hasVehicle);
    if (!mounted) return;
    final visitorId = response.visitor.id;
    if (visitorId == null) {
      Get.back();
      return;
    }
    Get.offNamed(AppRoutes.visitorDetail, arguments: visitorId);
  }

  /// Reports exactly what the backend returned.
  ///
  /// A slot is shown only when the response contains one; the visitor state is
  /// always the backend's own label and is never converted to "Confirmed".
  Future<void> _showRegistrationResult(
    VisitorRegistrationResponse response, {
    required bool requestedParking,
  }) {
    final request = response.request;
    final assigned = request?.hasAssignedSlot ?? false;
    final hasNestedRequest = request != null;
    final status = VisitorDisplayStatus.resolve(
      response.visitor,
      now: DateTime.now(),
      checkIn: hasNestedRequest ? request.checkIn : response.visitor.checkIn,
      checkOut: hasNestedRequest ? request.checkOut : response.visitor.checkOut,
      hasCheckInOutEvidence:
          hasNestedRequest || response.visitor.hasCheckInOutEvidence,
    );
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          !requestedParking || assigned
              ? 'Visitor registered'
              : 'Visitor registered - parking not confirmed',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status.showBadge
                  ? '${response.visitor.name} · ${status.label}'
                  : response.visitor.name,
            ),
            if (!requestedParking) ...[
              8.h.heightBox(),
              const Text('No parking was requested for this visit.'),
            ] else if (assigned) ...[
              8.h.heightBox(),
              Text('Parking slot ${request!.slot} is assigned.'),
            ] else ...[
              8.h.heightBox(),
              const Text(
                'The backend did not return an assigned parking slot. '
                'Check the visitor details for the latest parking status.',
              ),
            ],
            if (request != null) ...[
              8.h.heightBox(),
              Text(
                'Parking request: ${request.stateLabel}',
                style: TextStyle(fontSize: 12.sp),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('View visitor'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: const AppDetailAppBar(
        title: 'Register visitor',
        subtitle: 'Create a visitor record for your unit',
      ),
      body: Form(
        key: _formKey,
        child: Obx(() {
          final submitting = controller.isRegisteringVisitor.value;
          return ListView(
            key: const Key('register-visitor-scroll'),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              MediaQuery.viewInsetsOf(context).bottom + AppSpacing.pageBottom,
            ),
            children: [
            AppCard(
              color: tokens.brandTint,
              borderColor: tokens.brandSoft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.badge_outlined, color: tokens.brand),
                  10.w.widthBox(),
                  Expanded(
                    child: Text(
                      'Your visitor is registered for your unit. If they '
                      'arrive by car, choose a parking slot before submitting.',
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 14.sp,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            20.h.heightBox(),
            AppSectionHeader(title: 'Visitor details'),
            10.h.heightBox(),
            AppCard(
              child: Column(
                children: [
                  AppTextField(
                    fieldKey: const Key('visitor-name-field'),
                    label: 'Visitor name',
                    controller: _nameController,
                    hint: 'Jamie Johnson',
                    icon: Icons.person_outline_rounded,
                    enabled: !submitting,
                    textCapitalization: TextCapitalization.words,
                  ),
                  AppSpacing.fieldGap.heightBox(),
                  AppTextField(
                    fieldKey: const Key('visitor-phone-field'),
                    label: 'Phone (optional)',
                    controller: _phoneController,
                    hint: '+959 9 000 000',
                    icon: Icons.phone_outlined,
                    enabled: !submitting,
                    keyboardType: TextInputType.phone,
                  ),
                  AppSpacing.fieldGap.heightBox(),
                  AppTextField(
                    fieldKey: const Key('visitor-email-field'),
                    label: 'Email (optional)',
                    controller: _emailController,
                    hint: 'visitor@example.com',
                    icon: Icons.mail_outline_rounded,
                    enabled: !submitting,
                    keyboardType: TextInputType.emailAddress,
                  ),
                ],
              ),
            ),
            AppSpacing.sectionGap.heightBox(),
            AppSectionHeader(title: 'Visit schedule'),
            10.h.heightBox(),
            VisitorScheduleFields(
              arrivalDate: _arrivalDate,
              arrivalTime: _arrivalTime,
              departureDate: _departureDate,
              departureTime: _departureTime,
              arrivalMonth: _arrivalMonth,
              departureMonth: _departureMonth,
              onArrivalMonthChanged: _shiftArrivalMonth,
              onDepartureMonthChanged: _shiftDepartureMonth,
              onArrivalDateSelected: _selectArrivalDate,
              onDepartureDateSelected: _selectDepartureDate,
              onArrivalTimePressed: _pickArrivalTime,
              onDepartureTimePressed: _pickDepartureTime,
              arrivalFirstAllowedDate: _today,
              departureFirstAllowedDate: VisitScheduleRules.laterDate(
                _today,
                _arrivalDate,
              ),
              durationLabel: _durationLabel,
              errorText: _scheduleError,
              enabled: !submitting,
            ),
            AppSpacing.sectionGap.heightBox(),
            VisitorVehicleFields(
              hasVehicle: _hasVehicle,
              enabled: !submitting,
              onHasVehicleChanged: (value) {
                setState(() => _hasVehicle = value);
                _onSlotInputsChanged();
              },
              plateController: _plateController,
              brandController: _brandController,
              modelController: _modelController,
              colorController: _colorController,
            ),
            if (_hasVehicle) ...[
              AppSpacing.sectionGap.heightBox(),
              if (_slotQuery == null)
                AppCard(
                  child: Text(
                    'Select a valid arrival and departure before choosing a '
                    'parking slot.',
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 12.sp,
                    ),
                  ),
                )
              else
                VisitorSlotPicker(
                  controller: controller,
                  enabled: !submitting,
                ),
            ],
            AppSpacing.sectionGap.heightBox(),
            AppCard(
              child: AppTextField(
                fieldKey: const Key('visitor-note-field'),
                label: 'Note (optional)',
                controller: _noteController,
                hint: 'Anything the visitor or lobby should know',
                icon: Icons.notes_rounded,
                enabled: !submitting,
                maxLines: 3,
                maxLength: VisitorRegistrationRequest.maxNoteLength,
              ),
            ),
            18.h.heightBox(),
            if (_error != null) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: AppPalette.danger,
                  ),
                  8.w.widthBox(),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: AppPalette.danger,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              12.h.heightBox(),
            ],
            AppPrimaryAction(
              key: const Key('submit-visitor'),
              label: submitting ? 'Registering…' : 'Register visitor',
              icon: Icons.person_add_alt_1_rounded,
              isLoading: submitting,
              onPressed: submitting ? null : _submit,
            ),
          ],
          );
        }),
      ),
    );
  }
}
