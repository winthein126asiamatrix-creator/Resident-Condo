import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_times.dart';
import '../../../../core/utils/app_timezone.dart';
import '../../../../core/utils/condo_time.dart';
import '../../../../core/utils/idempotency_key.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../domain/entities/visitor_registration.dart';
import '../controllers/parking_visitor_controller.dart';
import '../widgets/visitor_form_fields.dart';

/// Registers a visitor through `POST /parking/visitors`.
///
/// The parking request is created by the backend when a vehicle is declared;
/// this page never claims a slot was assigned and never opens the Parking flow.
class RegisterVisitorPage extends StatefulWidget {
  const RegisterVisitorPage({super.key});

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
  late TimeOfDay _arrivalTime;
  late DateTime _departureDate;
  late TimeOfDay _departureTime;
  late DateTime _arrivalMonth;
  late DateTime _departureMonth;

  bool _hasVehicle = false;
  String? _error;

  /// One key per payload: identical retries reuse it, a changed form gets a
  /// new one, and a success clears it.
  String? _idempotencyKey;
  String? _idempotencySignature;

  @override
  void initState() {
    super.initState();
    final first = AppTimes.nextFullHour(DateTime.now());
    _arrivalDate = DateTime(first.year, first.month, first.day);
    _arrivalTime = TimeOfDay.fromDateTime(first);
    final departureTime = AppTimes.addHours(_arrivalTime, 2);
    _departureDate = AppTimes.rollsOver(_arrivalTime, departureTime)
        ? _arrivalDate.add(const Duration(days: 1))
        : _arrivalDate;
    _departureTime = departureTime;
    _arrivalMonth = DateTime(_arrivalDate.year, _arrivalDate.month);
    _departureMonth = DateTime(_departureDate.year, _departureDate.month);
  }

  @override
  void dispose() {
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

  DateTime? get _arrivalInstant => _instantFor(_arrivalDate, _arrivalTime);

  DateTime? get _departureInstant =>
      _instantFor(_departureDate, _departureTime);

  DateTime _instantFor(DateTime date, TimeOfDay time) {
    return AppTimezone.toUtcDateTime(
      date:
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
      time:
          '${time.hour.toString().padLeft(2, '0')}:'
          '${time.minute.toString().padLeft(2, '0')}',
      timeZone: condoDisplayTimeZone,
    );
  }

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

  void _selectArrivalDate(DateTime date) {
    setState(() {
      _arrivalDate = date;
      _normalizeDeparture();
    });
  }

  void _selectDepartureDate(DateTime date) {
    setState(() => _departureDate = date);
  }

  /// Keeps the departure after the arrival whenever the arrival changes.
  void _normalizeDeparture() {
    final arrival = _arrivalInstant;
    if (arrival == null) return;
    final departure = _departureInstant;
    if (departure != null && departure.isAfter(arrival)) {
      if (_departureDate.isBefore(_arrivalDate)) {
        _departureDate = _arrivalDate;
      }
      return;
    }
    final next = AppTimes.addHours(_arrivalTime, 1);
    _departureTime = next;
    _departureDate = AppTimes.rollsOver(_arrivalTime, next)
        ? _arrivalDate.add(const Duration(days: 1))
        : _arrivalDate;
    _departureMonth = DateTime(_departureDate.year, _departureDate.month);
  }

  Future<void> _pickArrivalTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrivalTime,
      helpText: 'Arrival time',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _arrivalTime = picked;
      _normalizeDeparture();
    });
  }

  Future<void> _pickDepartureTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _departureTime,
      helpText: 'Departure time',
    );
    if (picked == null || !mounted) return;
    setState(() => _departureTime = picked);
  }

  // ------------------------------------------------------------------
  // Validation and submission
  // ------------------------------------------------------------------

  String? _validate() {
    if (_nameController.text.trim().isEmpty) {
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
    if (_hasVehicle && _plateController.text.trim().isEmpty) {
      return 'License plate is required when a vehicle is registered.';
    }
    if (_noteController.text.length > VisitorRegistrationRequest.maxNoteLength) {
      return 'The note cannot exceed '
          '${VisitorRegistrationRequest.maxNoteLength} characters.';
    }
    return null;
  }

  Future<void> _submit() async {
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
    final visitorId = response.visitor.id;
    if (visitorId == null) {
      Get.back();
      return;
    }
    Get.offNamed(AppRoutes.visitorDetail, arguments: visitorId);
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
        child: ListView(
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
                      'Your visitor is registered for your unit. A parking '
                      'slot is only assigned when the parking request gets one.',
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 12.sp,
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
                    textCapitalization: TextCapitalization.words,
                  ),
                  AppSpacing.fieldGap.heightBox(),
                  AppTextField(
                    fieldKey: const Key('visitor-phone-field'),
                    label: 'Phone (optional)',
                    controller: _phoneController,
                    hint: '+959 9 000 000',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),
                  AppSpacing.fieldGap.heightBox(),
                  AppTextField(
                    fieldKey: const Key('visitor-email-field'),
                    label: 'Email (optional)',
                    controller: _emailController,
                    hint: 'visitor@example.com',
                    icon: Icons.mail_outline_rounded,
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
              durationLabel: _durationLabel,
            ),
            AppSpacing.sectionGap.heightBox(),
            VisitorVehicleFields(
              hasVehicle: _hasVehicle,
              onHasVehicleChanged: (value) {
                setState(() => _hasVehicle = value);
              },
              plateController: _plateController,
              brandController: _brandController,
              modelController: _modelController,
              colorController: _colorController,
            ),
            AppSpacing.sectionGap.heightBox(),
            AppCard(
              child: AppTextField(
                fieldKey: const Key('visitor-note-field'),
                label: 'Note (optional)',
                controller: _noteController,
                hint: 'Anything the visitor or lobby should know',
                icon: Icons.notes_rounded,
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
            Obx(
              () => AppPrimaryAction(
                key: const Key('submit-visitor'),
                label: controller.isRegisteringVisitor.value
                    ? 'Registering…'
                    : 'Register visitor',
                icon: Icons.person_add_alt_1_rounded,
                isLoading: controller.isRegisteringVisitor.value,
                onPressed: controller.isRegisteringVisitor.value
                    ? null
                    : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
