import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_segmented_control.dart';
import '../../../../core/widgets/app_section.dart';
import '../../domain/entities/parking.dart';
import '../controllers/parking_controller.dart';
import '../widgets/parking_widgets.dart';

enum _VisitorStep { form, confirm, done }

class VisitorParkingFormPage extends StatefulWidget {
  const VisitorParkingFormPage({super.key});

  @override
  State<VisitorParkingFormPage> createState() => _VisitorParkingFormPageState();
}

class _VisitorParkingFormPageState extends State<VisitorParkingFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _brandModel = TextEditingController();
  final _color = TextEditingController();
  final _plate = TextEditingController();
  final _purpose = TextEditingController();

  ResidentVehicleType _vehicleType = ResidentVehicleType.car;
  DateTime? _visitDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  _VisitorStep _step = _VisitorStep.form;
  VisitorParkingRequest? _draft;
  String? _formError;

  ParkingController get _controller => Get.find<ParkingController>();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _brandModel.dispose();
    _color.dispose();
    _plate.dispose();
    _purpose.dispose();
    super.dispose();
  }

  static String _hhmm(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String get _startValue => _startTime == null ? '' : _hhmm(_startTime!);

  String get _endValue => _endTime == null ? '' : _hhmm(_endTime!);

  Future<void> _pickDate() async {
    final today = VisitorParkingRules.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _visitDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() => _visitDate = VisitorParkingRules.dateOnly(picked));
  }

  Future<void> _pickTime({required bool start}) async {
    final initial = (start ? _startTime : _endTime) ?? TimeOfDay.now();
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      if (start) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  void _review() {
    final formValid = _formKey.currentState?.validate() ?? false;
    final error = VisitorParkingRules.validate(
      visitorName: _name.text,
      phone: _phone.text,
      brandModel: _brandModel.text,
      color: _color.text,
      licensePlate: _plate.text,
      visitDate: _visitDate,
      startTime: _startValue,
      endTime: _endValue,
    );
    if (!formValid) {
      setState(() => _formError = null);
      return;
    }
    if (error != null) {
      setState(() => _formError = error);
      return;
    }
    setState(() {
      _formError = null;
      _draft = VisitorParkingRequest(
        id: '',
        visitorName: _name.text.trim(),
        phone: _phone.text.trim(),
        vehicleType: _vehicleType,
        brandModel: _brandModel.text.trim(),
        color: _color.text.trim(),
        licensePlate: _plate.text.trim().toUpperCase(),
        visitDate: _visitDate!,
        startTime: _startValue,
        endTime: _endValue,
        purpose: _purpose.text.trim(),
        status: VisitorRequestStatus.pending,
        requestedOn: DateTime.now(),
      );
      _step = _VisitorStep.confirm;
    });
  }

  Future<void> _submit() async {
    final draft = _draft;
    if (draft == null) return;
    final created = await _controller.registerVisitorParking(
      visitorName: draft.visitorName,
      phone: draft.phone,
      vehicleType: draft.vehicleType,
      brandModel: draft.brandModel,
      color: draft.color,
      licensePlate: draft.licensePlate,
      visitDate: draft.visitDate,
      startTime: draft.startTime,
      endTime: draft.endTime,
      purpose: draft.purpose,
    );
    if (!mounted) return;
    if (created == null) {
      showAppFeedback(
        context,
        title: 'Unable to register',
        message: _controller.errorMessage.value ?? 'Please try again.',
        isError: true,
      );
      return;
    }
    setState(() => _step = _VisitorStep.done);
  }

  void _back() {
    switch (_step) {
      case _VisitorStep.form:
        Get.back();
      case _VisitorStep.confirm:
        setState(() => _step = _VisitorStep.form);
      case _VisitorStep.done:
        Get.back();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: switch (_step) {
          _VisitorStep.form => 'Register Visitor',
          _VisitorStep.confirm => 'Confirm Request',
          _VisitorStep.done => 'Request Submitted',
        },
        onBack: _back,
      ),
      body: switch (_step) {
        _VisitorStep.form => _buildForm(),
        _VisitorStep.confirm => _buildConfirm(),
        _VisitorStep.done => _buildDone(context),
      },
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.pageTop,
          AppSpacing.gutter,
          32,
        ),
        children: <Widget>[
          AppSectionCard(
            title: 'Visitor Information',
            child: Column(
              children: <Widget>[
                AppTextField(
                  fieldKey: const Key('visitor-name-field'),
                  label: 'Visitor Name',
                  controller: _name,
                  hint: 'e.g. Aung Min Thu',
                  icon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the visitor name.'
                      : null,
                ),
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('visitor-phone-field'),
                  label: 'Phone Number',
                  controller: _phone,
                  hint: '09 xxx xxx xxx',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the phone number.'
                      : null,
                ),
              ],
            ),
          ),
          12.h.heightBox(),
          AppSectionCard(
            title: 'Vehicle Information',
            child: Column(
              children: <Widget>[
                AppSegmentedControl<ResidentVehicleType>(
                  segments: const <ResidentVehicleType, String>{
                    ResidentVehicleType.car: 'Car',
                    ResidentVehicleType.motorcycle: 'Motorcycle',
                    ResidentVehicleType.van: 'Van',
                  },
                  value: _vehicleType,
                  onChanged: (value) => setState(() => _vehicleType = value),
                  icons: const <ResidentVehicleType, IconData>{
                    ResidentVehicleType.car: Icons.directions_car_outlined,
                    ResidentVehicleType.motorcycle: Icons.two_wheeler,
                    ResidentVehicleType.van: Icons.airport_shuttle,
                  },
                  optionKey: (value) => 'visitor-type-${value.name}',
                ),
                12.h.heightBox(),
                AppTextField(
                  fieldKey: const Key('visitor-brand-field'),
                  label: 'Brand / Model',
                  controller: _brandModel,
                  hint: 'e.g. Suzuki Swift',
                  icon: Icons.directions_car_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the vehicle brand and model.'
                      : null,
                ),
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('visitor-color-field'),
                  label: 'Color',
                  controller: _color,
                  hint: 'e.g. Red',
                  icon: Icons.palette_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the vehicle color.'
                      : null,
                ),
                AppSpacing.fieldGap.heightBox(),
                AppTextField(
                  fieldKey: const Key('visitor-plate-field'),
                  label: 'License Plate Number',
                  controller: _plate,
                  hint: 'e.g. YGN 3C-4412',
                  icon: Icons.confirmation_number_outlined,
                  textCapitalization: TextCapitalization.characters,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter the license plate.'
                      : null,
                ),
              ],
            ),
          ),
          12.h.heightBox(),
          AppSectionCard(
            title: 'Visit Schedule',
            child: Column(
              children: <Widget>[
                AppPickerField(
                  fieldKey: const Key('visitor-date-field'),
                  label: 'Visit Date',
                  value: _visitDate == null
                      ? 'Select date'
                      : AppDates.format(_visitDate!),
                  icon: Icons.calendar_today_outlined,
                  onPressed: _pickDate,
                ),
                12.h.heightBox(),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppPickerField(
                        fieldKey: const Key('visitor-start-field'),
                        label: 'Start Time',
                        value: _startTime == null
                            ? 'Select'
                            : _startTime!.format(context),
                        icon: Icons.schedule_rounded,
                        onPressed: () => _pickTime(start: true),
                      ),
                    ),
                    10.w.widthBox(),
                    Expanded(
                      child: AppPickerField(
                        fieldKey: const Key('visitor-end-field'),
                        label: 'End Time',
                        value: _endTime == null
                            ? 'Select'
                            : _endTime!.format(context),
                        icon: Icons.schedule_rounded,
                        onPressed: () => _pickTime(start: false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          12.h.heightBox(),
          AppSectionCard(
            title: 'Additional Information',
            child: AppTextField(
              fieldKey: const Key('visitor-purpose-field'),
              label: 'Purpose of Visit (optional)',
              controller: _purpose,
              hint: 'e.g. Family visit',
              icon: Icons.notes_rounded,
              maxLines: 2,
            ),
          ),
          if (_formError != null) ...<Widget>[
            10.h.heightBox(),
            Text(
              _formError!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12.sp,
              ),
            ),
          ],
          16.h.heightBox(),
          AppPrimaryAction(
            label: 'Review Request',
            icon: Icons.arrow_forward_rounded,
            onPressed: _review,
          ),
        ],
      ),
    );
  }

  Widget _buildConfirm() {
    final draft = _draft;
    if (draft == null) return const SizedBox.shrink();
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.pageTop,
        AppSpacing.gutter,
        32,
      ),
      children: <Widget>[
        Text(
          'Please review the details before submitting.',
          style: TextStyle(
            color: AppThemeTokens.of(context).muted,
            fontSize: 12.5.sp,
          ),
        ),
        12.h.heightBox(),
        VisitorRequestSummary(request: draft),
        12.h.heightBox(),
        const ParkingInfoNote(
          text: 'A parking slot will be assigned by management after approval.',
        ),
        16.h.heightBox(),
        Obx(
          () => AppPrimaryAction(
            label: 'Submit Request',
            icon: Icons.check_rounded,
            isLoading: _controller.isSubmitting.value,
            onPressed: _controller.isSubmitting.value ? null : _submit,
          ),
        ),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: tokens.brandTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_rounded,
                size: 48,
                color: tokens.brand,
              ),
            ),
            16.h.heightBox(),
            Text(
              'Request submitted',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.ink,
                fontSize: 22.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            8.h.heightBox(),
            Text(
              "Management will review your visitor parking request. You'll "
              'see the status under Requests.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: tokens.muted,
                fontSize: 12.5.sp,
                height: 1.4,
              ),
            ),
            24.h.heightBox(),
            AppPrimaryAction(
              label: 'View Requests',
              icon: Icons.receipt_long_outlined,
              onPressed: () => Get.back(),
            ),
          ],
        ),
      ),
    );
  }
}
