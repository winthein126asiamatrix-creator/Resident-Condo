import 'package:expandable_text/expandable_text.dart';
import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:test/features/session/presentation/controllers/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/routes/app_routes.dart';

import '../../../../core/theme/app_palette.dart';

import '../../../../core/theme/app_theme_tokens.dart';

import '../../../../core/utils/app_dates.dart';

import '../../../../core/utils/app_formatters.dart';

import '../../../../core/widgets/app_card.dart';

import '../../../../core/widgets/app_dialogs.dart';

import '../../../../core/widgets/app_section.dart';

import '../../../../core/widgets/app_state_message.dart';

import '../../../../core/widgets/app_status_pill.dart';

import '../../domain/entities/lease.dart';

import '../controllers/lease_controller.dart';

import '../../../../core/widgets/app_detail_app_bar.dart';

import '../../../../core/theme/app_spacing.dart';

class LeasePage extends GetView<LeaseController> {
  const LeasePage({super.key});

  /// Pops when there is history. The lease page can be the first route when a
  /// notification or the renewal flow replaced the stack, and
  /// [Navigator.maybePop] silently does nothing in that case. Falling back to
  /// the home shell keeps the back button usable.
  void _goBack(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      Get.offAllNamed(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Rental & lease',
        onBack: () => _goBack(context),
        actions: [
          IconButton(
            onPressed: controller.loadLeases,
            tooltip: 'Refresh lease',
            icon: Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        final lease = controller.leases.firstWhereOrNull((e)=>e.isActive);
        if (controller.isLoading.value && controller.leases.isEmpty) {
          return Center(child: CircularProgressIndicator());
        }
        if (controller.errorMessage.value != null &&
            controller.leases.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load lease',
            message: controller.errorMessage.value!,
            icon: Icons.description_outlined,
            actionLabel: 'Try again',
            onAction: controller.loadLeases,
          );
        }
        if (lease== null) {
          return AppStateMessage(
            title: 'No active lease',
            message:
                'Your rental agreement will appear here once it is registered.',
            icon: Icons.home_work_outlined,
            actionLabel: 'Refresh',
            onAction: controller.loadLeases,
          );
        }
      
        return RefreshIndicator(
          onRefresh: controller.loadLeases,
          child: ListView(
            key: Key('lease-scroll'),
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              32,
            ),
            children: [
            //  for (final lease in controller.leases.reversed.take(1)) ...[
                _LeaseProgressCard(
                  lease: lease,
                  perspective: controller.rentPerspectiveLabel,
                  renewalStatus: controller.blockingRenewalFor(lease)?.status,
                  approvedRenewal: controller.approvedRenewalForCard(lease),
                ),
                16.h.heightBox(),
                AppSectionCard(
                  title: 'People on the lease',
                  child: Column(
                    children: [
                      _PartyTile(party: lease.owner),
                      if (lease.tenant != null) ...[
                        Divider(height: 20),
                        _PartyTile(party: lease.tenant!),
                      ],
                    ],
                  ),
                ),
                16.h.heightBox(),
                AppSectionCard(
                  title: 'Lease terms',
                  child: Column(
                    children: [
                      AppLabelValueRow(
                        label: 'Agreement',
                        value: lease.reference,
                      ),
                      AppLabelValueRow(
                        label: 'Start date',
                        value: AppDates.format(lease.startDate),
                      ),
                      AppLabelValueRow(
                        label: 'End date',
                        value: AppDates.format(lease.endDate),
                      ),
                      AppLabelValueRow(
                        label: 'Rent due',
                        value: 'Day ${lease.rentDueDay} of each month',
                      ),
                      AppLabelValueRow(
                        label: 'Security deposit',
                        value: AppFormatters.money(
                          lease.securityDeposit,
                          lease.currency,
                        ),
                      ),
                      AppLabelValueRow(
                        label: 'Last rent date',
                        value: lease.lastRentPaymentDate,
                      ),
                    ],
                  ),
                ),
                22.h.heightBox(),
                AppSectionHeader(title: 'Renewal requests'),
                4.h.heightBox(),
                _RenewalList(controller: controller, lease: lease),
                20.h.heightBox(),
                FilledButton.icon(
                  key: Key('request-lease-renewal'),
                  onPressed: controller.upcomingApprovedRenewalFor(lease)!=null
                      ? null
                      :(controller.blockingRenewalFor(lease)?.status ?? RenewalStatus.withdrawn) == .pending?null:
                       () {
                          vibrateNow();
                          controller.selectLease(lease);
                          Get.toNamed(AppRoutes.leaseRenewal);
                        },
                  icon: Icon(Icons.autorenew_rounded, size: 18),
                  label: Text(switch (controller
                      .blockingRenewalFor(lease)
                      ?.status) {
                    RenewalStatus.approved => 'Renewal approved',
                    RenewalStatus.pending => 'Renewal under review',
                    _ =>
                      controller.upcomingApprovedRenewalFor(lease)==null
                          ? 'Request renewal'
                          : 'Renewal unavailable',
                  }),
                  style: FilledButton.styleFrom(
                    minimumSize: Size.fromHeight(52),
                  ),
                ),
                if (controller.blockingRenewalFor(lease) != null ||
                    !controller.canRequestRenewal(lease)) ...[
                  8.h.heightBox(),
                  Text(
                    controller.renewalUnavailableMessage(lease),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                  ),
                ] else ...[
                  8.h.heightBox(),
                  Text(
                    'Rent is billed separately from your monthly condo fee.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                  ),
                ],
             // ],
            ],
          ),
        );
      }),
    );
  }
}

class _LeaseProgressCard extends StatelessWidget {
  const _LeaseProgressCard({
    required this.lease,
    required this.perspective,
    this.renewalStatus,
    this.approvedRenewal,
  });
  final Lease lease;
  final String perspective;
  final RenewalStatus? renewalStatus;
  final LeaseRenewal? approvedRenewal;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final upcomingRenewal = approvedRenewal;
    final color = switch (lease.status) {
      LeaseStatus.expired => AppPalette.danger,
      LeaseStatus.expiringSoon => AppPalette.warning,
      LeaseStatus.terminated => tokens.faint,
      LeaseStatus.unknown => tokens.faint,
      _ => AppPalette.success,
    };

    return AppHeroPanel(
      icon: Icons.description_rounded,
      title: lease.unitLabel,
      subtitle:
          '${lease.reference} · $perspective '
          '${AppFormatters.money(lease.monthlyRent, lease.currency)} / month',
      footnote: lease.status == LeaseStatus.terminated
          ? 'This lease has been terminated. Renewal requests are no longer available.'
          : lease.status == LeaseStatus.expired
          ? 'This term has ended. Renewal requests are no longer available.'
          : lease.hasExpired
          ? 'This term has ended. Submit a renewal to continue the tenancy.'
          : 'Ends ${AppDates.format(lease.endDate)} · ${lease.daysRemaining} days left',
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [AppStatusPill(label: lease.status.label)],
      ),
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Term progress',
                style: TextStyle(
                  color: tokens.brandOnDark,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Spacer(),
              Text(
                AppFormatters.percent(lease.progress),
                style: TextStyle(
                  color: tokens.brandOnDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          8.h.heightBox(),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: lease.progress.clamp(0, 1),
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              valueColor: AlwaysStoppedAnimation<Color>(tokens.brandOnDark),
            ),
          ),
          10.h.heightBox(),
          Row(
            children: [
              Text(
                AppDates.formatShort(lease.startDate),
                style: TextStyle(
                  color: tokens.brandOnDarkMuted,
                  fontSize: 11.sp,
                ),
              ),
              Spacer(),
              Text(
                AppDates.formatShort(lease.endDate),
                style: TextStyle(
                  color: tokens.brandOnDarkMuted,
                  fontSize: 11.sp,
                ),
              ),
            ],
          ),
          if (upcomingRenewal != null) ...[
            14.h.heightBox(),
            Divider(color: Colors.white.withValues(alpha: 0.22), height: 1),
            12.h.heightBox(),
            //    if (renewalStatus != null) ...[
            //   6.h.heightBox(),
            //   AppStatusPill(
            //     label: renewalStatus == RenewalStatus.approved
            //         ? 'Renewal approved'
            //         : 'Renewal pending',
            //     color: renewalStatus == RenewalStatus.approved
            //         ? AppPalette.success
            //         : AppPalette.warning,
            //   ),
            // ],
            //  AppStatusPill(
            //     label: 'Renewal Approved',
            //     color: renewalStatus == RenewalStatus.approved
            //         ? AppPalette.success
            //         : AppPalette.warning,
            //   ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: tokens.brandOnDark,
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Text(
                'Renewal Approved',
                style: TextStyle(
                  color: tokens.brand,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            4.h.heightBox(),
            Text(
              'Upcoming Lease Term',
              style: TextStyle(
                color: tokens.brandOnDarkMuted,
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            2.h.heightBox(),
            Text(
              '${upcomingRenewal.proposedStart} – ${upcomingRenewal.proposedEnd}',
              style: TextStyle(
                color: tokens.brandOnDark,
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            4.h.heightBox(),
            Text(
              'Your new lease term will begin on ${upcomingRenewal.proposedStart}.',
              style: TextStyle(color: tokens.brandOnDarkMuted, fontSize: 11.sp),
            ),
          ],
        ],
      ),
    );
  }
}

class _PartyTile extends StatelessWidget {
  const _PartyTile({required this.party});
  final LeaseParty party;

  /// Whether [party] is the currently signed-in resident.
  ///
  /// Compared by stable user id, never by name or phone number. When no
  /// session is available, the party is treated as someone else.
  bool get _isCurrentUser {
    if (!Get.isRegistered<SessionController>()) return false;
    final currentUserId = Get.find<SessionController>().currentUser?.id;
    if (currentUserId == null || currentUserId <= 0) return false;
    final partyId = party.id?.trim();
    if (partyId == null || partyId.isEmpty) return false;
    return int.tryParse(partyId) == currentUserId;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: tokens.brandSoft,
          child: Text(
            party.initials,
            style: TextStyle(color: tokens.brand, fontWeight: FontWeight.w800),
          ),
        ),
        12.w.widthBox(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(party.name, style: TextStyle(fontWeight: FontWeight.w800)),
              2.h.heightBox(),
              Text(
                party.role.label,
                style: TextStyle(color: tokens.muted, fontSize: 11.sp),
              ),
              2.h.heightBox(),
              Text(
                party.phone,
                style: TextStyle(color: tokens.faint, fontSize: 11.sp),
              ),
            ],
          ),
        ),
        if (party.phone.isNotEmpty && !_isCurrentUser)
          IconButton(
            tooltip: 'Call ${party.name}',
            onPressed: () => _call(context),
            icon: Icon(Icons.call_outlined, color: tokens.brand),
          ),
      ],
    );
  }

  Future<void> _call(BuildContext context) async {
    final number = _dialableNumber(party.phone);
    if (number == null) {
      showAppFeedback(
        context,
        title: 'Call ${party.name}',
        message: 'No valid phone number is available.',
        isError: true,
      );
      return;
    }

    try {
      final opened = await launchUrl(
        Uri(scheme: 'tel', path: number),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted) {
        showAppFeedback(
          context,
          title: 'Call ${party.name}',
          message: 'Unable to open the dialer. Please try again.',
          isError: true,
        );
      }
    } catch (_) {
      if (context.mounted) {
        showAppFeedback(
          context,
          title: 'Call ${party.name}',
          message: 'Unable to open the dialer. Please try again.',
          isError: true,
        );
      }
    }
  }

  /// Strips the formatting a phone number may carry and returns a `tel:` safe
  /// value, or null when there is nothing dialable.
  static String? _dialableNumber(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\s\-().]'), '');
    if (!RegExp(r'^\+?\d{3,15}$').hasMatch(cleaned)) {
      return null;
    }
    return cleaned;
  }
}

class _RenewalList extends StatelessWidget {
  const _RenewalList({required this.controller, required this.lease});
  final LeaseController controller;
  final Lease lease;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final items = controller.renewalsFor(lease);
    if (items.isEmpty) {
      return AppCard(
        child: Text(
          'No renewal request yet. Start one at least 60 days before the end '
          'of the term.',
          style: TextStyle(color: tokens.muted, fontSize: 12.sp, height: 1.4),
        ),
      );
    }
    return Column(
      children: [
        for (final renewal in items)
          Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: _RenewalCard(
              controller: controller,
              renewal: renewal,
              currency: lease.currency,
            ),
          ),
      ],
    );
  }
}

class _RenewalCard extends StatelessWidget {
  const _RenewalCard({
    required this.controller,
    required this.renewal,
    required this.currency,
  });
  final LeaseController controller;
  final LeaseRenewal renewal;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final color = switch (renewal.status) {
      RenewalStatus.approved => AppPalette.success,
      RenewalStatus.declined => AppPalette.danger,
      RenewalStatus.rejected => AppPalette.danger,
      RenewalStatus.withdrawn => tokens.faint,
      RenewalStatus.cancelled => tokens.faint,
      RenewalStatus.pending => AppPalette.warning,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppStatusPill(label: renewal.status.label),
              Spacer(),
              Text(
                renewal.requestedOn,
                style: TextStyle(color: tokens.faint, fontSize: 11.sp),
              ),
            ],
          ),
          12.h.heightBox(),
          Text(
            '${AppFormatters.money(renewal.proposedRent, currency)} / month',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17.sp),
          ),
          4.h.heightBox(),
          Text(
            '${renewal.proposedStart} | ${renewal.proposedEnd}',
            style: TextStyle(color: tokens.mutedStrong, fontSize: 12.sp),
          ),
          if (renewal.note.isNotEmpty) ...[
            8.h.heightBox(),
            ExpandableText(
              renewal.note,
              maxLines: 3,
              expandText: 'See more',
              collapseText: 'See less',
              animation: true,
              linkColor: tokens.seed,
              style: TextStyle(
                color: tokens.muted,
                fontSize: 12.sp,
                height: 1.4,
              ),
            ),
          ],
          8.h.heightBox(),
          Text(
            'Requested by ${renewal.requestedBy}'
            '${renewal.decideOn && renewal.decidedOn != null ? ' · updated ${renewal.decidedOn}' : ''}',
            style: TextStyle(color: tokens.faint, fontSize: 11.sp),
          ),
          if (renewal.status == RenewalStatus.pending) ...[
            12.h.heightBox(),
            OutlinedButton.icon(
              key: Key('withdraw-renewal-${renewal.id}'),
              onPressed: () => _withdraw(context),
              icon: Icon(Icons.undo_rounded, size: 18),
              label: Text('Withdraw request'),
              style: OutlinedButton.styleFrom(
                foregroundColor: tokens.brand,
                side: BorderSide(color: tokens.border),
                minimumSize: Size.fromHeight(44),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _withdraw(BuildContext context) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Withdraw renewal request?',
      message:
          'The pending renewal for ${renewal.proposedStart} will be cancelled. '
          'You can submit a new one afterwards.',
      confirmLabel: 'Withdraw',
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    final updated = await controller.withdrawRenewal(renewal);
    if (!context.mounted) {
      return;
    }
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to withdraw' : 'Renewal withdrawn',
      message: updated == null
          ? (controller.errorMessage.value ?? 'Please try again.')
          : 'The request was withdrawn.',
      isError: updated == null,
    );
  }
}
