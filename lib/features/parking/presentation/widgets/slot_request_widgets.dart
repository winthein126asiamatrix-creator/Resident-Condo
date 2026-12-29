import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/sized_box_extensions.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/parking.dart';
import '../controllers/parking_controller.dart';

/// Status colour shared by the request cards, the pills and the details sheet.
Color slotRequestStatusColor(ParkingSlotRequestStatus status) =>
    slotRequestStatusTone(status).fill;

AppStatusTone slotRequestStatusTone(ParkingSlotRequestStatus status) =>
    switch (status) {
      ParkingSlotRequestStatus.pending => AppStatusTone.pending,
      ParkingSlotRequestStatus.submitted => AppStatusTone.pending,
      ParkingSlotRequestStatus.approved => AppStatusTone.approved,
      ParkingSlotRequestStatus.rejected => AppStatusTone.rejected,
      ParkingSlotRequestStatus.active => AppStatusTone.active,
    };

/// Compact status badge for an additional slot request.
class SlotRequestStatusPill extends StatelessWidget {
  const SlotRequestStatusPill({required this.status, super.key});

  final ParkingSlotRequestStatus status;

  @override
  Widget build(BuildContext context) {
    return AppStatusPill(
      label: status.label,
      color: slotRequestStatusColor(status),
      textColor: Colors.white,
      dense: true,
    );
  }
}

/// Opens the additional slot request form as a bottom sheet.
///
/// Returns true when a request was submitted, so the page can confirm it.
Future<bool> showAdditionalSlotRequestSheet(
  BuildContext context, {
  required ParkingController controller,
}) async {
  final tokens = AppThemeTokens.of(context);
  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: tokens.surface,
    clipBehavior: Clip.antiAlias,

    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (_) => _AdditionalSlotRequestSheet(controller: controller),
  );
  return submitted ?? false;
}

class _AdditionalSlotRequestSheet extends StatefulWidget {
  const _AdditionalSlotRequestSheet({required this.controller});

  final ParkingController controller;

  @override
  State<_AdditionalSlotRequestSheet> createState() =>
      _AdditionalSlotRequestSheetState();
}

class _AdditionalSlotRequestSheetState
    extends State<_AdditionalSlotRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();

  int _months = 1;
  DateTime? _startDate;
  String? _dateError;
  String? _submitError;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = SlotRequestRules.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _startDate = SlotRequestRules.dateOnly(picked);
      _dateError = null;
    });
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_startDate == null) {
      setState(() => _dateError = 'Choose the preferred start date.');
    }
    if (!formValid || _startDate == null) return;

    final created = await widget.controller.submitSlotRequest(
      durationInMonths: _months,
      preferredStartDate: _startDate!,
      notes: _notes.text,
    );
    if (!mounted) return;
    if (created == null) {
      setState(() {
        _submitError =
            widget.controller.errorMessage.value ?? 'Please try again.';
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      // Keeps the actions reachable while the keyboard is open.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            10,
            AppSpacing.gutter,
            AppSpacing.pageBottom,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const _SheetHandle(),
                14.h.heightBox(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: tokens.brandTint,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Icon(
                        Icons.add_road_rounded,
                        color: tokens.brand,
                        size: 22,
                      ),
                    ),
                    12.w.widthBox(),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Request Additional Parking Slot',
                            style: TextStyle(
                              color: tokens.ink,
                              fontSize: 17.sp,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          3.h.heightBox(),
                          Text(
                            'Management reviews every request before extra '
                            'slots are assigned.',
                            style: TextStyle(
                              color: tokens.muted,
                              fontSize: 12.sp,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    4.w.widthBox(),
                    IconButton(
                      key: const Key('slot-request-close'),
                      onPressed: () => Navigator.of(context).pop(false),
                      tooltip: 'Close',
                      icon: Icon(Icons.close_rounded, color: tokens.muted),
                    ),
                  ],
                ),
                16.h.heightBox(),
                _slotsSelector(context, tokens),
                14.h.heightBox(),
                AppPickerField(
                  fieldKey: const Key('slot-request-date-field'),
                  label: 'Preferred Start Date',
                  value: _startDate == null
                      ? 'Select date'
                      : AppDates.format(_startDate!),
                  icon: Icons.event_available_outlined,
                  onPressed: _pickDate,
                ),
                if (_dateError != null) ...<Widget>[
                  6.h.heightBox(),
                  Text(
                    _dateError!,
                    style: TextStyle(
                      color: AppPalette.danger,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                14.h.heightBox(),
                AppTextField(
                  fieldKey: const Key('slot-request-notes-field'),
                  label: 'Additional Notes (optional)',
                  controller: _notes,
                  hint: 'Anything else management should know?',
                  icon: Icons.edit_note_rounded,
                  maxLines: 2,
                ),
                if (_submitError != null) ...<Widget>[
                  10.h.heightBox(),
                  _SubmitError(message: _submitError!),
                ],
                18.h.heightBox(),
                // Stacked full-width actions, matching the app's dialogs: a
                // long primary label never clips on a narrow phone.
                AppOutlinedButton(
                  key: const Key('slot-request-cancel'),
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                10.h.heightBox(),
                Obx(
                  () => AppPrimaryAction(
                    key: const Key('slot-request-submit'),
                    label: 'Submit Request',
                    icon: Icons.send_rounded,
                    isLoading: widget.controller.isSubmittingSlotRequest.value,
                    onPressed: widget.controller.isSubmittingSlotRequest.value
                        ? null
                        : _submit,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slotsSelector(BuildContext context, AppThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Rental Duration(Months)',
          style: AppTextStyles.of(context).fieldLabel,
        ),
        AppSpacing.fieldLabelGap.heightBox(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'How long do you need the parking space?',
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              ),
              _SlotStepperButton(
                key: const Key('slot-request-slots-minus'),
                icon: Icons.remove_rounded,
                onPressed: _months > 1 ? () => setState(() => _months--) : null,
              ),
              10.w.widthBox(),
              SizedBox(
                width: 24,
                child: Text(
                  '$_months',
                  key: const Key('slot-request-slots-value'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              10.w.widthBox(),
              _SlotStepperButton(
                key: const Key('slot-request-slots-plus'),
                icon: Icons.add_rounded,
                onPressed: _months < SlotRequestRules.maxSlotsPerRequest
                    ? () => setState(() => _months++)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SlotStepperButton extends StatelessWidget {
  const _SlotStepperButton({
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final enabled = onPressed != null;
    return Material(
      color: enabled ? tokens.brandTint : tokens.surfaceMuted,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: enabled
            ? () {
                vibrateNow();
                onPressed!();
              }
            : null,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 18,
            color: enabled ? tokens.brand : tokens.faint,
          ),
        ),
      ),
    );
  }
}

class _SubmitError extends StatelessWidget {
  const _SubmitError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 17,
            color: AppPalette.danger,
          ),
          8.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppPalette.danger,
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One submitted additional slot request, shown on the Parking page.
class SlotRequestCard extends StatelessWidget {
  const SlotRequestCard({
    required this.request,
    required this.onTap,
    super.key,
  });

  final ParkingSlotRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      key: Key('slot-request-card-${request.id}'),
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tokens.brandTint,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.local_parking_rounded,
                  color: tokens.brand,
                  size: 20,
                ),
              ),
              10.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      request.name,
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    2.h.heightBox(),
                    Text(
                      'Requested ${AppDates.format(request.startDate)}',
                      style: TextStyle(color: tokens.muted, fontSize: 14.sp),
                    ),
                  ],
                ),
              ),
              8.w.widthBox(),
              SlotRequestStatusPill(status: request.status),
            ],
          ),
          10.h.heightBox(),
          Wrap(
            spacing: 14,
            runSpacing: 5,
            children: <Widget>[
              _SlotRequestMeta(
                icon: Icons.confirmation_number_outlined,
                text: '${request.durationMonths} months',
              ),
              _SlotRequestMeta(
                icon: Icons.event_available_outlined,
                text: 'Start ${AppDates.format(request.startDate)}',
              ),
            ],
          ),
          8.h.heightBox(),
          Row(
            children: <Widget>[
              Text(
                'View Details',
                style: TextStyle(
                  color: tokens.brand,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, size: 18, color: tokens.faint),
            ],
          ),
        ],
      ),
    );
  }
}

/// Renders submitted additional parking slot requests.
///
/// The overview passes [ParkingController.recentSlotRequests]; the full page
/// passes every request. Cards and the details sheet are shared, so the two
/// surfaces cannot drift. The approval workflow is untouched: a pending
/// request never adds to the entitlement here.
class SlotRequestsList extends StatelessWidget {
  const SlotRequestsList({required this.requests, super.key});

  final List<ParkingSlotRequest> requests;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (var index = 0; index < requests.length; index++) ...<Widget>[
          if (index > 0) 10.h.heightBox(),
          SlotRequestCard(
            request: requests[index],
            onTap: () =>
                showSlotRequestDetailsSheet(context, request: requests[index]),
          ),
        ],
      ],
    );
  }
}

class _SlotRequestMeta extends StatelessWidget {
  const _SlotRequestMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 13, color: tokens.muted),
        4.w.widthBox(),
        Text(
          text,
          style: TextStyle(color: tokens.muted, fontSize: 14.sp),
        ),
      ],
    );
  }
}

/// Read-only details for a submitted additional slot request.
Future<void> showSlotRequestDetailsSheet(
  BuildContext context, {
  required ParkingSlotRequest request,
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
    builder: (_) => _SlotRequestDetailsSheet(request: request),
  );
}

class _SlotRequestDetailsSheet extends StatelessWidget {
  const _SlotRequestDetailsSheet({required this.request});

  final ParkingSlotRequest request;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          10,
          AppSpacing.gutter,
          AppSpacing.pageBottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const _SheetHandle(),
            14.h.heightBox(),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Request Details',
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                  icon: Icon(Icons.close_rounded, color: tokens.muted),
                ),
              ],
            ),
            14.h.heightBox(),
            Row(
              children: <Widget>[
                Text(
                  request.name,
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                SlotRequestStatusPill(status: request.status),
              ],
            ),
            12.h.heightBox(),
            AppSectionCard(
              title: 'Request',
              child: Column(
                children: <Widget>[
                  AppLabelValueRow(
                    label: 'Rental Duration',
                    value: '${request.durationMonths}',
                  ),
                  AppLabelValueRow(
                    label: 'Request date',
                    value: AppDates.format(request.startDate),
                  ),
                  AppLabelValueRow(
                    label: 'Preferred start',
                    value: AppDates.format(request.startDate),
                  ),
                  AppLabelValueRow(
                    label: 'Status',
                    value: request.status.label,
                  ),
                ],
              ),
            ),
            12.h.heightBox(),
            if (request.note.trim().isNotEmpty) ...<Widget>[
              12.h.heightBox(),
              AppSectionCard(
                title: 'Additional notes',
                child: Text(
                  request.note,
                  style: TextStyle(
                    color: tokens.mutedStrong,
                    fontSize: 13.sp,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            12.h.heightBox(),
            ParkingInfoNote(
              text: request.status.addsToEntitlement
                  ? 'The approved slots are already included in your entitled '
                        'slot count.'
                  : 'Extra slots are added to your entitlement only after '
                        'management approves this request.',
            ),
          ],
        ),
      ),
    );
  }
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

/// Short informational note used inside the slot request sheets.
///
/// Ported from the phase2 parking widgets so the sheet does not depend on the
/// old parking page widgets.
class ParkingInfoNote extends StatelessWidget {
  const ParkingInfoNote({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 15, color: tokens.brand),
          8.w.widthBox(),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: tokens.mutedStrong,
                fontSize: 12.sp,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
