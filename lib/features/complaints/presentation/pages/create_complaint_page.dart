import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_picker_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/complaint.dart';
import '../controllers/complaint_controller.dart';

class CreateComplaintPage extends StatefulWidget {
  const CreateComplaintPage({super.key});

  @override
  State<CreateComplaintPage> createState() => _CreateComplaintPageState();
}

class _CreateComplaintPageState extends State<CreateComplaintPage> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  ComplaintCategoryOption? _selectedCategory;
  String _error = '';

  ComplaintController get controller => Get.find<ComplaintController>();

  /// The selected category resolved against the current API-driven options.
  ComplaintCategoryOption? get _category {
    final options = controller.categoryOptions;
    if (options.isEmpty) return null;
    final selected = _selectedCategory;
    if (selected != null) {
      for (final option in options) {
        if (option.code == selected.code) return option;
      }
    }
    return options.first;
  }

  @override
  void initState() {
    super.initState();
    final unit = controller.currentUnitLabel.trim();
    if (unit.isNotEmpty) {
      _locationController.text = unit;
    }
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppDetailAppBar(title: 'File a complaint'),
      body: Form(
        key: _formKey,
        child: Obx(() {
          final options = controller.categoryOptions;
          final selected = _category;
          final message = _error;
          return ListView(
            key: const Key('complaint-create-scroll'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              MediaQuery.viewInsetsOf(context).bottom + AppSpacing.pageBottom,
            ),
            children: [
              AppTextField(
                fieldKey: const Key('complaint-subject-field'),
                label: 'Subject',
                hint: 'Short summary of the issue',
                icon: Icons.title_rounded,
                controller: _subjectController,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 4) {
                    return 'Subject must be at least 4 characters.';
                  }
                  if (text.length > 120) {
                    return 'Subject must be 120 characters or fewer.';
                  }
                  return null;
                },
              ),
              AppSpacing.fieldGap.heightBox(),
              AppTextField(
                fieldKey: const Key('complaint-description-field'),
                label: 'Description',
                hint: 'Describe what happened, when, and how often.',
                icon: Icons.notes_rounded,
                controller: _descriptionController,
                maxLines: 5,
                minLines: 4,
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 10) {
                    return 'Description must be at least 10 characters.';
                  }
                  if (text.length > 2000) {
                    return 'Description must be 2000 characters or fewer.';
                  }
                  return null;
                },
              ),
              AppSpacing.fieldGap.heightBox(),
              if (options.isNotEmpty)
                AppSelectField<ComplaintCategoryOption>(
                  fieldKey: const Key('complaint-category-field'),
                  label: 'Category',
                  icon: Icons.category_outlined,
                  value: selected ?? options.first,
                  items: options,
                  itemBuilder: (category) => category.label,
                  onChanged: (value) =>
                      setState(() => _selectedCategory = value),
                )
              else if (controller.isLoadingCategories.value)
                AppPickerField(
                  fieldKey: const Key('complaint-category-field'),
                  label: 'Category',
                  value: 'Loading categories...',
                  icon: Icons.category_outlined,
                  enabled: false,
                  onPressed: () {},
                )
              else ...[
                Text(
                  'Category',
                  style: TextStyle(
                    color: tokens.muted,
                    fontWeight: FontWeight.w500,
                    fontSize: 14.sp,
                  ),
                ),
                8.h.heightBox(),
                AppCard(
                  key: const Key('complaint-category-field'),
                  borderRadius: AppRadius.lg,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: controller.categoriesError.value != null
                        ? AppStateMessage(
                            title: 'Unable to load categories',
                            message: controller.categoriesError.value!,
                            icon: Icons.category_outlined,
                            actionLabel: 'Try again',
                            onAction: () =>
                                controller.loadCategories(forceRefresh: true),
                          )
                        : AppStateMessage(
                            title: 'No categories available',
                            message: 'Complaint categories cannot be loaded right now.',
                            icon: Icons.category_outlined,
                          ),
                  ),
                ),
              ],
              AppSpacing.fieldGap.heightBox(),
              AppTextField(
                fieldKey: const Key('complaint-location-field'),
                label: 'Location (optional)',
                hint: 'Building, floor, or unit',
                icon: Icons.place_outlined,
                controller: _locationController,
                textInputAction: TextInputAction.done,
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length > 120) {
                    return 'Location must be 120 characters or fewer.';
                  }
                  return null;
                },
              ),
              AppSpacing.sectionGap.heightBox(),
              if (message.isNotEmpty) ...[
                Container(
                  key: const Key('complaint-form-error'),
                  width: double.infinity,
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: colorScheme.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: colorScheme.error,
                      ),
                      8.w.widthBox(),
                      Expanded(
                        child: Text(
                          message,
                          style: TextStyle(
                            color: colorScheme.error,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                14.h.heightBox(),
              ],
              AppPrimaryAction(
                key: const Key('submit-complaint'),
                onPressed:
                    controller.isSubmitting.value ||
                        controller.isLoadingCategories.value ||
                        selected == null
                    ? null
                    : _submit,
                isLoading: controller.isSubmitting.value,
                label: controller.isSubmitting.value
                    ? 'Submitting...'
                    : 'Submit complaint',
                icon: Icons.send_rounded,
              ),
            ],
          );
        }),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _error = '');
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;

    final category = _category;
    if (category == null) {
      setState(() => _error = 'Select a valid category before submitting.');
      return;
    }

    final subject = _subjectController.text.trim();
    final description = _descriptionController.text.trim();
    final location = _locationController.text.trim();

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Submit complaint?',
      message: 'The community team will review "$subject" and update you here.',
      confirmLabel: 'Submit',
    );
    if (!confirmed || !mounted) return;

    final complaint = await controller.fileComplaint(
      categoryCode: category.code,
      subject: subject,
      description: description,
      location: location.isEmpty ? null : location,
    );
    if (!mounted) return;
    if (complaint == null) {
      setState(() {
        _error = controller.errorMessage.value ?? 'Submission failed.';
      });
      return;
    }
    Get.offNamed(AppRoutes.complaintDetail, arguments: complaint.id);
  }
}
