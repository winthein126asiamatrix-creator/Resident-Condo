import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import 'package:flutter/material.dart';

import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/config/app_environment.dart';

import '../../../../core/localization/app_locale_controller.dart';

import '../../../../core/theme/app_radius.dart';

import '../../../../core/theme/app_spacing.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/widgets/app_dialogs.dart';

import '../../../../core/widgets/app_form_field.dart';

import '../../../../core/widgets/authenticated_avatar.dart';

import '../../../auth/data/models/auth_user.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';

import '../../../config/domain/entities/condo_config.dart';

import '../../../config/presentation/controllers/condo_config_controller.dart';

import '../../../dashboard/presentation/controllers/dashboard_controller.dart';

import '../controllers/profile_controller.dart';

import '../widgets/edit_profile_sheet.dart';

import '../widgets/language_picker_sheet.dart';

/// The greeting line at the top of the profile page.
class _PageHeader extends StatelessWidget {
  const _PageHeader();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Profile',
                style: TextStyle(
                  fontSize: 26.sp,
                  fontWeight: FontWeight.w800,
                  color: tokens.ink,
                  letterSpacing: -0.4,
                ),
              ),
              4.h.heightBox(),
              Text(
                'Manage your resident details and preferences',
                style: TextStyle(color: tokens.muted, fontSize: 13.sp),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ProfilePage extends GetView<ProfileController> {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final localeController = Get.find<AppLocaleController>();
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          final auth = Get.isRegistered<AuthController>()
              ? Get.find<AuthController>()
              : null;
          final hasProfile = controller.user != null;
          final user = controller.user ?? AuthUser.empty;
          final isRetrying = auth?.isInitializingSession.value ?? false;
          final config = Get.isRegistered<CondoConfigController>()
              ? Get.find<CondoConfigController>()
              : null;
          bool enabled(CondoFeature feature) =>
              config == null || config.isFeatureEnabled(feature);

          return RefreshIndicator(
            onRefresh: controller.refreshProfile,
            child: ListView(
              key: const Key('profile-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.pageTop,
                AppSpacing.gutter,
                AppSpacing.pageBottom,
              ),
              children: [
                const _PageHeader(),
                AppSpacing.sectionGap.heightBox(),
                _ProfileHero(
                  user: user,
                  unitLabel: controller.unitLabel,
                  onEdit: hasProfile
                      ? () => _editProfile(context, user)
                      : () {},
                  isUploadingAvatar: hasProfile
                      ? controller.isUploadingAvatar
                      : false,
                  onChangeAvatar: hasProfile
                      ? () => _changeAvatar(context)
                      : () {},
                ),
                AppSpacing.sectionGap.heightBox(),
                _SectionCard(
                  icon: Icons.badge_outlined,
                  title: 'Personal information',
                  children: [
                    _InfoRow(
                      icon: Icons.person_outline_rounded,
                      label: 'Full name',
                      value: user.name.trim().isEmpty ? '—' : user.name,
                    ),
                    const _RowDivider(),
                    _InfoRow(
                      icon: Icons.mail_outline_rounded,
                      label: 'Email',
                      value: user.email ?? '—',
                    ),
                    const _RowDivider(),
                    _InfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: user.phone.trim().isEmpty ? '—' : user.phone,
                    ),
                    const _RowDivider(),
                    _InfoRow(
                      icon: Icons.apartment_rounded,
                      label: 'Unit',
                      value: controller.unitLabel.isEmpty
                          ? '—'
                          : controller.unitLabel,
                    ),
                    if (!hasProfile) ...[
                      const _RowDivider(),
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: tokens.brandTint,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              child: Icon(
                                Icons.cloud_off_rounded,
                                size: 22,
                                color: tokens.brand,
                              ),
                            ),
                            12.h.heightBox(),
                            Text(
                              'Unable to load your profile',
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w800,
                                color: tokens.ink,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            4.h.heightBox(),
                            Text(
                              'Please try again in a moment.',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: tokens.muted,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            16.h.heightBox(),
                            if (isRetrying)
                              SizedBox(
                                height: 48,
                                child: Center(
                                  child: SizedBox.square(
                                    dimension: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: tokens.brand,
                                    ),
                                  ),
                                ),
                              )
                            else
                              FilledButton(
                                onPressed: () {
                                  vibrateNow();
                                  controller.refreshProfile();
                                },
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  backgroundColor: tokens.brand,
                                  foregroundColor: tokens.brandOnDark,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.lg,
                                    ),
                                  ),
                                ),
                                child: const Text('Try Again'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                AppSpacing.sectionGap.heightBox(),
                _SectionCard(
                  icon: Icons.tune_rounded,
                  title: 'Preferences',
                  children: [
                    _PreferenceRow(
                      icon: Icons.notifications_none_rounded,
                      label: 'Notification preferences',
                      value: controller.notificationsEnabled.value
                          ? 'Enabled'
                          : 'Disabled',
                      onTap: () {
                        vibrateNow();
                        _toggleNotifications(
                          context,
                          !controller.notificationsEnabled.value,
                        );
                      },
                      trailing: Switch.adaptive(
                        value: controller.notificationsEnabled.value,
                        onChanged: (enabled) =>
                            _toggleNotifications(context, enabled),
                      ),
                    ),
                    const _RowDivider(),
                    _ActionRow(
                      icon: Icons.palette_outlined,
                      label: 'App appearance',
                      onTap: () {
                        vibrateNow();
                        Get.toNamed(AppRoutes.appearance);
                      },
                    ),
                    const _RowDivider(),
                    _ActionRow(
                      icon: Icons.translate_rounded,
                      label: 'Language',
                      value: localeController.displayName(
                        localeController.locale.languageCode,
                      ),
                      onTap: () {
                        vibrateNow();
                        _chooseLanguage(context);
                      },
                    ),
                  ],
                ),
                AppSpacing.sectionGap.heightBox(),
                _SectionCard(
                  icon: Icons.grid_view_rounded,
                  title: 'Resident services',
                  children: [
                    _ActionRow(
                      icon: Icons.grid_view_rounded,
                      label: 'All resident services',
                      onTap: () {
                        vibrateNow();
                        Get.toNamed(AppRoutes.more);
                      },
                    ),
                    if (enabled(CondoFeature.lease))
                      _ServiceRow(
                        icon: Icons.description_outlined,
                        label: 'Rental & lease',
                        route: AppRoutes.lease,
                      ),
                    if (enabled(CondoFeature.visitors))
                      _ServiceRow(
                        icon: Icons.people_alt_outlined,
                        label: 'Visitors',
                        route: AppRoutes.visitors,
                      ),
                    if (enabled(CondoFeature.condoServices))
                      _ServiceRow(
                        icon: Icons.room_service_outlined,
                        label: 'Condo services',
                        route: AppRoutes.services,
                      ),
                    if (enabled(CondoFeature.convenienceStore))
                      _ServiceRow(
                        icon: Icons.storefront_outlined,
                        label: 'Convenience Store',
                        route: AppRoutes.store,
                      ),
                    if (enabled(CondoFeature.parking))
                      _ServiceRow(
                        icon: Icons.directions_car_outlined,
                        label: 'Parking',
                        route: AppRoutes.parking,
                      ),
                    if (enabled(CondoFeature.complaints))
                      _ServiceRow(
                        icon: Icons.support_agent_outlined,
                        label: 'Complaints',
                        route: AppRoutes.complaints,
                      ),
                    if (enabled(CondoFeature.rulesViolations))
                      _ServiceRow(
                        icon: Icons.gavel_outlined,
                        label: 'Rules & violations',
                        route: AppRoutes.rules,
                      ),
                  ],
                ),
                AppSpacing.sectionGap.heightBox(),
                _SectionCard(
                  icon: Icons.lock_outline_rounded,
                  title: 'Account',
                  children: [
                    _ActionRow(
                      icon: Icons.edit_outlined,
                      label: 'Edit profile',
                      onTap: () {
                        vibrateNow();
                        if (hasProfile) {
                          _editProfile(context, user);
                        }
                      },
                    ),
                    const _RowDivider(),
                    _ActionRow(
                      icon: Icons.lock_outline_rounded,
                      label: 'Change password',
                      onTap: () {
                        vibrateNow();
                        _changePassword(context);
                      },
                    ),
                    // const _RowDivider(),
                    // _ActionRow(
                    //   icon: Icons.credit_card_outlined,
                    //   label: 'Payment methods',
                    //   value: '•••• 4821',
                    //   onTap: () {
                    //     vibrateNow();
                    //     _showMessage(
                    //       context,
                    //       'Payment methods',
                    //       'Payment method management will be available soon.',
                    //     );
                    //   },
                    // ),
                    const _RowDivider(),
                    _ActionRow(
                      icon: Icons.help_outline_rounded,
                      label: 'Help & support',
                      onTap: () {
                        vibrateNow();
                        _showMessage(
                          context,
                          'Help & support',
                          'Our resident support team is here to help.',
                        );
                      },
                    ),
                  ],
                ),
                AppSpacing.sectionGap.heightBox(),
                AppInfoCard(
                  version: controller.appVersion.value,
                  buildNumber: controller.buildNumber.value,
                  environment: controller.environment.value,
                ),
                AppSpacing.sectionGap.heightBox(),
                OutlinedButton.icon(
                  onPressed: () => _confirmLogout(context),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC2410C),
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: Color(0xFFF0C6C0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Future<void> _toggleNotifications(BuildContext context, bool enabled) async {
    final updated = await controller.toggleNotifications(enabled);
    if (updated || !context.mounted) {
      return;
    }
    showAppFeedback(
      context,
      title: 'notificationPreferenceUpdateFailed'.tr,
      message:
          controller.notificationPreferenceError.value ??
          'notificationPreferenceUpdateFailed'.tr,
      isError: true,
    );
  }

  Future<void> _editProfile(BuildContext context, AuthUser user) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => EditProfileSheet(
        user: user,
        onSubmit: (name, email, phone) async {
          final accepted = await controller.updateProfile(
            name: name,
            email: email,
            phone: phone,
          );
          if (accepted) {
            return null;
          }
          return controller.profileUpdateError ?? 'profileUpdateFailed'.tr;
        },
      ),
    );
    if (updated == true && context.mounted) {
      showAppFeedback(
        context,
        title: 'profileUpdated'.tr,
        message: 'profileUpdatedMessage'.tr,
        isError: false,
      );
    }
  }

  Future<void> _chooseLanguage(BuildContext context) async {
    final localeController = Get.find<AppLocaleController>();
    final chosen = await showLanguagePickerSheet(
      context,
      localeController: localeController,
    );
    if (chosen == null || chosen == localeController.locale.languageCode) {
      return;
    }
    await localeController.setLanguageCode(chosen);
  }

  Future<void> _changeAvatar(BuildContext context) async {
    final uploaded = await controller.pickAndUploadAvatar();
    if (!context.mounted) {
      return;
    }
    final error = controller.avatarError.value;
    if (uploaded) {
      showAppFeedback(
        context,
        title: 'photoUpdated'.tr,
        message: 'photoUpdatedMessage'.tr,
        isError: false,
      );
      return;
    }
    if (error != null) {
      showAppFeedback(
        context,
        title: 'photoUpdateFailedTitle'.tr,
        message: error,
        isError: true,
      );
    }
  }

  Future<void> _changePassword(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final currentPassword = TextEditingController();
    final newPassword = TextEditingController();
    final confirmPassword = TextEditingController();

    try {
      final changed = await showAppFormDialog(
        context,
        title: 'changePassword'.tr,
        message: 'passwordHint'.tr,
        icon: Icons.lock_outline_rounded,
        confirmLabel: 'save'.tr,
        cancelLabel: 'cancel'.tr,
        pendingLabel: 'changingPassword'.tr,
        onConfirm: () async {
          if (!(formKey.currentState?.validate() ?? false)) {
            return AppConfirmResult.failure('');
          }
          final accepted = await controller.changePassword(
            currentPassword: currentPassword.text,
            newPassword: newPassword.text,
          );
          if (!accepted) {
            return AppConfirmResult.failure(
              controller.changePasswordError ?? 'changePasswordFailed'.tr,
            );
          }
          currentPassword.clear();
          newPassword.clear();
          confirmPassword.clear();
          return AppConfirmResult.success();
        },
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                fieldKey: const Key('change-password-current'),
                controller: currentPassword,
                label: 'currentPassword'.tr,
                obscureText: true,
                icon: Icons.lock_outline_rounded,
                textInputAction: TextInputAction.next,
                validator: (value) => value == null || value.isEmpty
                    ? 'currentPasswordRequired'.tr
                    : null,
              ),
              14.h.heightBox(),
              AppTextField(
                fieldKey: const Key('change-password-new'),
                controller: newPassword,
                label: 'newPassword'.tr,
                obscureText: true,
                icon: Icons.lock_reset_rounded,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'newPasswordRequired'.tr;
                  }
                  if (value.length < 8) {
                    return 'passwordTooShort'.tr;
                  }
                  if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
                      !RegExp(r'\d').hasMatch(value)) {
                    return 'passwordNeedsLetterAndNumber'.tr;
                  }
                  return null;
                },
              ),
              14.h.heightBox(),
              AppTextField(
                fieldKey: const Key('change-password-confirm'),
                controller: confirmPassword,
                label: 'confirmPassword'.tr,
                obscureText: true,
                icon: Icons.lock_reset_rounded,
                textInputAction: TextInputAction.done,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'confirmPasswordRequired'.tr;
                  }
                  if (value != newPassword.text) {
                    return 'passwordsDoNotMatch'.tr;
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      );
      if (changed && context.mounted) {
        showAppFeedback(
          context,
          title: 'passwordChanged'.tr,
          message: 'passwordChangedMessage'.tr,
          isError: false,
        );
      }
    } finally {
      currentPassword.dispose();
      newPassword.dispose();
      confirmPassword.dispose();
    }
  }

  void _showMessage(BuildContext context, String title, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$title: $message')));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Logout?'),
        content: Text('You will be signed out and asked to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Logout'),
          ),
        ],
      ),
    );
    if (shouldLogout != true) {
      return;
    }
    // Clears the stored tokens and the remembered details first, so the splash
    // will not quietly sign the resident back in on the next launch and no
    // later request can reuse the old credentials.
    await controller.signOut();
    if (Get.isRegistered<DashboardController>()) {
      final dashboard = Get.find<DashboardController>();
      dashboard.selectedTab.value = 0;
      dashboard.selectedFeature.value = 'dashboard';
    }
    Get.offAllNamed(AppRoutes.login);
  }
}

/// Installed application version and build information.
///
/// The values come from `PackageInfo`, which reads what Flutter embedded from
/// the root `pubspec.yaml` at build time; nothing here is hardcoded.
class AppInfoCard extends StatelessWidget {
  const AppInfoCard({
    required this.version,
    required this.buildNumber,
    this.environment,
    super.key,
  });

  final String? version;
  final String? buildNumber;
  final AppEnvironment? environment;

  @override
  Widget build(BuildContext context) {
    final env = environment;
    return _SectionCard(
      icon: Icons.info_outline_rounded,
      title: 'About App',
      children: [
        _InfoRow(
          icon: Icons.tag_rounded,
          label: 'App version',
          value: "${version ?? '—'} + $buildNumber",
        ),
        // const _RowDivider(),
        // _InfoRow(
        //   icon: Icons.build_rounded,
        //   label: 'Build number',
        //   value: buildNumber ?? '—',
        // ),
        if (env != null) ...[
          const _RowDivider(),
          _InfoRow(
            icon: Icons.tune_rounded,
            label: 'Environment',
            value: env.displayName,
          ),
        ],
      ],
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.user,
    required this.unitLabel,
    required this.onEdit,
    required this.isUploadingAvatar,
    required this.onChangeAvatar,
  });

  final AuthUser user;
  final String unitLabel;
  final VoidCallback onEdit;
  final bool isUploadingAvatar;
  final VoidCallback onChangeAvatar;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tokens.brand, tokens.brandDark],
        ),
        boxShadow: tokens.heroShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: tokens.brandOnDark.withValues(alpha: 0.45),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 31,
                      backgroundColor: tokens.brandOnDark,
                      child: AuthenticatedAvatar(
                        url: user.avatarUrl,
                        fallback: Text(
                          user.initials,
                          style: TextStyle(
                            color: tokens.brandDark,
                            fontSize: 21.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -6,
                    bottom: -6,
                    child: _AvatarCameraButton(
                      isUploading: isUploadingAvatar,
                      onTap: isUploadingAvatar ? null : onChangeAvatar,
                    ),
                  ),
                ],
              ),
              15.w.widthBox(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.brandOnDark,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (unitLabel.trim().isNotEmpty) ...[
                      6.h.heightBox(),
                      _UnitBadge(unit: unitLabel),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarCameraButton extends StatelessWidget {
  const _AvatarCameraButton({required this.isUploading, required this.onTap});

  final bool isUploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final label = isUploading ? 'uploadingPhoto'.tr : 'changeProfilePhoto'.tr;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        child: SizedBox.square(
          dimension: AppSpacing.minTouchTarget,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tokens.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.brand, width: 1.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.24),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: isUploading
                      ? SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: tokens.brand,
                          ),
                        )
                      : Icon(
                          Icons.photo_camera_rounded,
                          size: 16,
                          color: tokens.brandDark,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The unit number rendered as a translucent pill on the hero panel.
class _UnitBadge extends StatelessWidget {
  const _UnitBadge({required this.unit});

  final String unit;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: tokens.brandOnDark.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: tokens.brandOnDark.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.apartment_rounded,
            size: 13,
            color: tokens.brandOnDarkMuted,
          ),
          5.w.widthBox(),
          Flexible(
            child: Text(
              unit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.brandOnDark,
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children, this.icon});

  final String title;
  final IconData? icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: tokens.border),
        boxShadow: tokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: tokens.brandTint,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(icon, size: 17, color: tokens.brand),
                ),
                10.w.widthBox(),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.sp,
                    color: tokens.ink,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.cardGap.heightBox(),
          ...children,
        ],
      ),
    );
  }
}

/// A hairline between the rows of a card, inset so it starts after the icon.
class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.icon,
    required this.label,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _RowDivider(),
        _ActionRow(
          icon: icon,
          label: label,
          onTap: () {
            vibrateNow();
            Get.toNamed(route);
          },
        ),
      ],
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 34),
      child: Divider(height: 1, thickness: 1, color: tokens.border),
    );
  }
}

/// The rounded square icon that leads a row.
class _RowIcon extends StatelessWidget {
  const _RowIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(AppRadius.sm - 2),
      ),
      child: Icon(icon, size: 15, color: tokens.brand),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _RowIcon(icon: icon),
          12.w.widthBox(),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: tokens.muted, fontSize: 13.sp),
            ),
          ),
          10.w.widthBox(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.sp,
                color: tokens.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final content = Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _RowIcon(icon: icon),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.sp,
                    color: tokens.ink,
                  ),
                ),
                3.h.heightBox(),
                Text(
                  value,
                  style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: content,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              _RowIcon(icon: icon),
              12.w.widthBox(),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.sp,
                    color: tokens.ink,
                  ),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: TextStyle(color: tokens.muted, fontSize: 12.sp),
                ),
              4.w.widthBox(),
              Icon(Icons.chevron_right_rounded, color: tokens.faint, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
