import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/theme/app_palette.dart';

import '../../../../core/theme/app_radius.dart';

import '../../../../core/theme/app_spacing.dart';

import '../../../../core/theme/app_text_styles.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/utils/app_formatters.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_dialogs.dart';

import '../../../../core/widgets/app_section.dart';

import '../../../../core/widgets/app_state_message.dart';

import '../../../../core/widgets/app_status_pill.dart';

import '../../domain/entities/condo_service.dart';

import '../../domain/services/service_scheduling.dart';

import '../controllers/condo_service_controller.dart';

import '../widgets/service_date_picker.dart';

import '../widgets/service_selected_visit_bar.dart';

import '../widgets/service_time_slot_section.dart';

import '../widgets/service_widgets.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

import '../../../../core/widgets/app_form_field.dart';

class ServiceRequestPage extends StatefulWidget {
  const ServiceRequestPage({super.key});

  @override
  State<ServiceRequestPage> createState() => _ServiceRequestPageState();
}

class _ServiceRequestPageState extends State<ServiceRequestPage> {
  final CondoServiceController controller = Get.find<CondoServiceController>();

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    // Reuse the service handed over by the previous page; do NOT re-fetch
    // `GET /services/{id}`. Only load API-driven unavailable periods.
    CondoService? service;
    int? serviceId;
    if (args is CondoService) {
      service = args;
    } else if (args is int) {
      serviceId = args; // back-compat
    }
    final target = service ?? controller.selectedService.value;
    if (service != null) {
      controller.selectService(service);
    }
    final id = target?.id ?? serviceId;
    if (id != null) {
      controller.loadUnavailablePeriods(id);
    }
  }

  final TextEditingController _notesController = TextEditingController();

  final Map<String, dynamic> _bookingValues = <String, dynamic>{};
  final Map<String, String> _fieldErrors = <String, String>{};
  String _error = '';
  String? _initializedServiceId;

  /// True while a confirmation dialog is open or a submission is in flight,
  /// so duplicate submissions can't be triggered.
  bool _submittingLocally = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _initializeBookingForService(CondoService service) {
    if (_initializedServiceId == service.id.toString()) return;
    _initializedServiceId = service.id.toString();
    _bookingValues.clear();
    _fieldErrors.clear();
    for (final field in service.bookingFields) {
      if (field.defaultValue != null) {
        _bookingValues[field.key] = field.defaultValue;
      }
    }
  }

  String? _validateField(ServiceBookingField field) {
    final value = _bookingValues[field.key];
    if (field.required) {
      if (value == null) return 'Required';
      if (value is String && value.trim().isEmpty) return 'Required';
      if (value is List && value.isEmpty) return 'Required';
    }
    if (field.type == ServiceBookingFieldType.quantity && value != null) {
      final number = value is num ? value : num.tryParse('$value');
      if (number == null) return 'Enter a valid number';
      if (field.min != null && number < field.min!) {
        return 'Minimum ${field.min}';
      }
      if (field.max != null && number > field.max!) {
        return 'Maximum ${field.max}';
      }
    }
    return null;
  }

  bool _validateAll(CondoService service) {
    var valid = true;
    for (final field in service.bookingFields) {
      final error = _validateField(field);
      if (error != null) {
        _fieldErrors[field.key] = error;
        valid = false;
      } else {
        _fieldErrors.remove(field.key);
      }
    }

    // Confirm requires a valid date + an available time slot that is still
    // valid for the newly selected date. Re-read from current availability so
    // a slot that has just become unavailable can't slip through.
    final date = controller.selectedDate.value;
    final slot = controller.selectedSlot;
    final hasValidSchedule =
        controller.canConfirm &&
        date != null &&
        slot != null &&
        slot.isAvailable;
    if (!hasValidSchedule) {
      _error = 'Choose a preferred date and time slot.';
      valid = false;
    } else {
      _error = '';
    }
    return valid;
  }

  Future<void> _submit() async {
    // Prevent duplicate submissions.
    if (_submittingLocally || controller.isSubmitting.value) return;

    _error = '';
    final service = controller.selectedService.value;
    if (service == null) return;
    if (!_validateAll(service)) {
      setState(() {});
      return;
    }

    // Re-check the slot is still available right before confirming.
    final slot = controller.selectedSlot;
    if (slot == null || !slot.isAvailable) {
      setState(() {
        _error = 'That time slot is no longer available. Pick another.';
      });
      return;
    }

    _submittingLocally = true;
    if (mounted) setState(() {});
    try {
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Confirm booking?',
        message:
            '${service.name} on '
            '${controller.selectedVisitLabel ?? controller.selectedDateKey.value}.',
        confirmLabel: 'Confirm booking',
      );
      if (!confirmed || !mounted) return;

      // A slot could have become unavailable while the dialog was open.
      final stillSlot = controller.selectedSlot;
      if (!controller.isAvailabilityReady ||
          !controller.canConfirm ||
          stillSlot == null ||
          !stillSlot.isAvailable ||
          controller.scheduledDateForBooking == null ||
          controller.bookingSlotValue == null) {
        setState(() {
          _error = 'That time slot is no longer available. Pick another.';
        });
        return;
      }

      final request = await controller.bookService(
        service: service,
        // Consistent with the calendar selection and the submission payload.
        date:
            controller.scheduledDateForBooking ??
            controller.selectedDateKey.value!,
        slot: controller.bookingSlotValue ?? '',
        // Generated 1-hour slots have no backend `slot_id`; preserve `slot_id`
        // only when scheduling is backed by API-provided slots.
        slotId: controller.schedulingUnavailablePeriods != null
            ? null
            : controller.selectedSlotId.value,
        bookingDetails: Map<String, dynamic>.from(_bookingValues),
        notes: _notesController.text.trim(),
      );
      if (!mounted) return;
      if (request == null) {
        final message = controller.errorMessage.value ?? 'Booking failed.';
        vibrateNow();
        setState(() {
          _error = message;
        });
        showAppFeedback(
          context,
          title: 'Booking failed',
          message: message,
          isError: true,
        );
        return;
      }
      Get.offNamed(AppRoutes.serviceRequestDetail, arguments: request);
    } finally {
      _submittingLocally = false;
      if (mounted) setState(() {});
    }
  }

  Widget _buildBookingField(CondoService service, ServiceBookingField field) {
    final tokens = AppThemeTokens.of(context);
    final errorText = _fieldErrors[field.key];
    switch (field.type) {
      case ServiceBookingFieldType.quantity:
        return AppTextField(
          fieldKey: Key('booking-${field.key}'),
          label: field.label,
          hint: field.min != null ? 'Min ${field.min}' : null,
          keyboardType: TextInputType.number,
          onChanged: (value) {
            setState(() {
              _bookingValues[field.key] = int.tryParse(value) ?? value;
              _fieldErrors.remove(field.key);
            });
          },
        );
      case ServiceBookingFieldType.text:
        return AppTextField(
          fieldKey: Key('booking-${field.key}'),
          label: field.label,
          onChanged: (value) {
            setState(() {
              _bookingValues[field.key] = value;
              _fieldErrors.remove(field.key);
            });
          },
        );
      case ServiceBookingFieldType.singleSelect:
        return DropdownButtonFormField<String>(
          key: Key('booking-${field.key}'),
          decoration: InputDecoration(
            labelText: field.label,

            border: const OutlineInputBorder(),
          ),
          initialValue: _bookingValues[field.key] as String?,
          items: field.options
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option,
                  child: Text(option),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _bookingValues[field.key] = value;
              _fieldErrors.remove(field.key);
            });
          },
        );
      case ServiceBookingFieldType.multiSelect:
        final selected =
            (_bookingValues[field.key] as List?)?.cast<String>() ?? <String>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              field.label,
              style: TextStyle(
                color: tokens.mutedStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
            8.h.heightBox(),
            Wrap(
              spacing: 8,
              children: field.options.map((option) {
                final isSelected = selected.contains(option);
                return FilterChip(
                  label: Text(option),
                  selected: isSelected,
                  onSelected: (value) {
                    setState(() {
                      final next = List<String>.from(selected);
                      if (value) {
                        next.add(option);
                      } else {
                        next.remove(option);
                      }
                      _bookingValues[field.key] = next;
                      _fieldErrors.remove(field.key);
                    });
                  },
                );
              }).toList(),
            ),
            if (errorText != null) ...[
              4.h.heightBox(),
              Text(
                errorText,
                style: TextStyle(color: AppPalette.danger, fontSize: 12.sp),
              ),
            ],
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoadingDetail.value) {
        return Scaffold(
          appBar: AppDetailAppBar(title: 'Book a service'),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final service = controller.selectedService.value;
      if (service == null) {
        return Scaffold(
          appBar: AppDetailAppBar(title: 'Book a service'),
          body: AppStateMessage(
            title: 'No service selected',
            message: 'Pick a service from the catalogue first.',
            icon: Icons.room_service_outlined,
            actionLabel: 'Back to services',
            onAction: () => Get.offNamed(AppRoutes.services),
          ),
        );
      }
      if (!service.isActive) {
        return Scaffold(
          appBar: AppDetailAppBar(title: 'Book a service'),
          body: AppStateMessage(
            title: 'Service unavailable',
            message: 'This service is not available for booking.',
            icon: Icons.block_rounded,
            actionLabel: 'Back to services',
            onAction: () => Get.offNamed(AppRoutes.services),
          ),
        );
      }
      _initializeBookingForService(service);
      final styles = AppTextStyles.of(context);
      final error = _error.isNotEmpty ? _error : controller.errorMessage.value;

      final selectedDate = controller.selectedDate.value;
      final visibleMonth = controller.visibleMonth.value;
      final selectedSlotId = controller.selectedSlotId.value;
      final period = controller.selectedTimePeriod.value;
      final hideBooked = controller.hideBookedTimes.value;

      final selectedTimeLabel = controller.selectedSlot == null
          ? ''
          : ServiceScheduling.slotLabel(controller.selectedSlot!);

      return Scaffold(
        appBar: AppDetailAppBar(title: 'Book a service'),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.pageTop,
            AppSpacing.gutter,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.pageBottom,
          ),
          children: [
            Text(
              'Choose a preferred date and time. The concierge team will confirm your booking.',
              style: styles.caption,
            ),
            16.h.heightBox(),
            _SelectedServiceCard(service: service),
            22.h.heightBox(),
            if (service.bookingFields.isNotEmpty) ...[
              AppSectionCard(
                title: 'Booking details',
                subtitle: 'Provide the details required for this service.',
                child: Column(
                  children: [
                    for (final field in service.bookingFields) ...[
                      _buildBookingField(service, field),
                      12.h.heightBox(),
                    ],
                  ],
                ),
              ),
              18.h.heightBox(),
            ],

            // --- Date & Time selection -------------------------------------
            // ============================================================
            // DATE PICKER UI - VARIANT A: EXISTING CALENDAR
            // ============================================================
            // ServiceDatePicker(
            //   key: const Key('service-date-picker'),
            //   service: service,
            //   selectedDate: selectedDate,
            //   visibleMonth: visibleMonth,
            //   onPreviousMonth: controller.goToPreviousMonth,
            //   onNextMonth: controller.goToNextMonth,
            //   onDateSelected: (day) {
            //     controller.onDateSelected(day);
            //     setState(() => _error = '');
            //   },
            // ),

            // ============================================================
            // DATE PICKER UI - VARIANT B: HORIZONTAL DATE CARDS
            // ============================================================
            HorizontalDateCardPicker(
              key: const Key('service-date-picker-horizontal'),
              service: service,
              selectedDate: selectedDate,
              visibleMonth: visibleMonth,
              unavailablePeriods: controller.schedulingUnavailablePeriods,
              timezone: controller.schedulingTimezone,
              onPreviousMonth: controller.goToPreviousMonth,
              onNextMonth: controller.goToNextMonth,
              onDateSelected: (day) {
                controller.onDateSelected(day);
                setState(() => _error = '');
              },
            ),
            16.h.heightBox(),
            ServiceTimeSlotSection(
              key: const Key('service-time-slot-section'),
              isLoading: controller.isAvailabilityLoading.value,
              error: controller.availabilityError.value,
              selectedDateLabel: controller.timeSlotHeaderLabel,
              allSlots: controller.selectedDateSlots,
              period: period,
              hideBooked: hideBooked,
              selectedSlotId: selectedSlotId,
              onPeriodChanged: controller.setTimePeriod,
              onHideBookedChanged: controller.setHideBookedTimes,
              onSlotSelected: (slot) {
                controller.selectSlot(slot);
                setState(() => _error = '');
              },
              onRetry: controller.refreshAvailability,
            ),
            8.h.heightBox(),
            Text('Each booking is 1 hour.', style: styles.caption),
            18.h.heightBox(),
            AppSectionCard(
              title: 'Additional details',
              subtitle: 'Share access instructions or anything else we need.',
              child: AppTextField(
                fieldKey: Key('service-notes-field'),
                label: 'Notes for the team',
                controller: _notesController,
                hint: 'Anything the team should know.',
                maxLines: 3,
              ),
            ),
            22.h.heightBox(),
            AppSectionCard(
              title: 'Booking summary',
              child: Column(
                children: [
                  AppLabelValueRow(label: 'Service', value: service.name),
                  AppLabelValueRow(
                    label: 'Date',
                    value: selectedDate == null
                        ? ''
                        : ServiceScheduling.formatDate(selectedDate),
                  ),
                  AppLabelValueRow(
                    label: 'Time slot',
                    value: selectedTimeLabel,
                  ),
                  AppLabelValueRow(
                    label: 'Service fee',
                    value: [
                      AppFormatters.money(
                        service.price,
                        service.pricing.currency ?? '',
                      ),
                      if (service.productUom?.displayName != null &&
                          service.productUom!.displayName!.isNotEmpty)
                        service.productUom!.displayName!,
                    ].join(' / '),
                    emphasize: true,
                  ),
                ],
              ),
            ),
            if (error != null && error.isNotEmpty) ...[
              12.h.heightBox(),
              _InlineError(message: error),
            ],
            8.h.heightBox(),
          ],
        ),
        bottomNavigationBar: ServiceSelectedVisitBar(
          selectedVisitLabel: controller.selectedVisitLabel,
          canConfirm: controller.canConfirm,
          isSubmitting: controller.isSubmitting.value || _submittingLocally,
          onConfirm: _submit,
        ),
      );
    });
  }
}

class _SelectedServiceCard extends StatelessWidget {
  const _SelectedServiceCard({required this.service});

  final CondoService service;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final styles = AppTextStyles.of(context);
    return AppCard(
      color: tokens.brandTint,
      borderColor: tokens.brandBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconTile(
                icon: serviceIcon(service.categoryKey),
                color: tokens.brandOnDark,
                size: 46,
              ),
              12.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: styles.cardTitle,
                    ),
                    4.h.heightBox(),
                    Text(
                      '${service.categoryDisplay} · ${service.provider}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.muted, fontSize: 11.5.sp),
                    ),
                  ],
                ),
              ),
            ],
          ),
          10.h.heightBox(),
          Text(
            service.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.mutedStrong,
              fontSize: 12.5.sp,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 17, color: AppPalette.danger),
          8.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: AppPalette.danger,
                fontSize: 12.sp,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
