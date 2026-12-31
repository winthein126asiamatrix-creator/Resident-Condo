import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/complaint.dart';
import '../controllers/complaint_controller.dart';
import '../widgets/complaint_widgets.dart';

class ComplaintsPage extends StatefulWidget {
  const ComplaintsPage({super.key});

  @override
  State<ComplaintsPage> createState() => _ComplaintsPageState();
}

class _ComplaintsPageState extends State<ComplaintsPage> {
  late final ComplaintController controller = Get.find<ComplaintController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(title: 'Complaints'),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value && controller.complaints.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.errorMessage.value != null &&
              controller.complaints.isEmpty) {
            return AppStateMessage(
              title: 'Unable to load complaints',
              message: controller.errorMessage.value!,
              icon: Icons.report_problem_outlined,
              actionLabel: 'Try again',
              onAction: controller.refreshComplaints,
            );
          }
          return RefreshIndicator(
            onRefresh: controller.refreshComplaints,
            child: ListView(
              key: const Key('complaints-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.pageTop,
                AppSpacing.gutter,
                AppSpacing.pageBottom,
              ),
              children: [
                if (controller.isShowingCachedData.value) ...[
                  const _CachedNotice(),
                  12.h.heightBox(),
                ],
                AppHeroPanel(
                  icon: Icons.support_agent_rounded,
                  title: 'Complaints',
                  subtitle:
                      '${controller.openCount} open  ·  '
                      '${controller.closedCount} closed',
                  footnote:
                      'Complaints are reviewed by the community team. Rule '
                      'breaks are tracked separately under Rules & violations.',
                ),
                18.h.heightBox(),
                AppPrimaryAction(
                  key: const Key('file-complaint'),
                  onPressed: () => Get.toNamed(AppRoutes.complaintCreate),
                  label: 'File complaint',
                  icon: Icons.add_comment_rounded,
                  trailingIcon: Icons.arrow_forward_rounded,
                  centerContent: false,
                ),
                24.h.heightBox(),
                AppSectionHeader(
                  title: 'Open complaints',
                  count: controller.openCount,
                ),
                10.h.heightBox(),
                if (controller.openComplaints.isEmpty)
                  AppStateMessage(
                    title: 'No open complaints',
                    message: controller.complaints.isEmpty
                        ? 'File a complaint and the community team will review it here.'
                        : 'You have no open complaints.',
                    icon: Icons.check_circle_outline_rounded,
                  )
                else
                  for (final complaint in controller.openComplaints)
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.cardGap),
                      child: _ComplaintCard(
                        controller: controller,
                        complaint: complaint,
                      ),
                    ),
                if (controller.closedComplaints.isNotEmpty) ...[
                  16.h.heightBox(),
                  AppSectionHeader(
                    title: 'Closed',
                    count: controller.closedCount,
                  ),
                  10.h.heightBox(),
                  for (final complaint in controller.closedComplaints)
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.cardGap),
                      child: _ComplaintCard(
                        controller: controller,
                        complaint: complaint,
                      ),
                    ),
                ],
                if (controller.hasMore) ...[
                  12.h.heightBox(),
                  Center(
                    child: controller.isLoadingMore.value
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : AppTextButton(
                            label: 'Load more complaints',
                            icon: Icons.expand_more_rounded,
                            onPressed: controller.loadMore,
                          ),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _CachedNotice extends StatelessWidget {
  const _CachedNotice();

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return AppCard(
      borderRadius: AppRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: tokens.muted),
          10.w.widthBox(),
          Expanded(
            child: Text(
              'Showing saved complaints. Pull down to try again.',
              style: TextStyle(color: tokens.muted, fontSize: 14.sp),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.controller, required this.complaint});

  final ComplaintController controller;
  final Complaint complaint;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final category = controller
        .categoryLabelFor(complaint.categoryCode, complaint.categoryLabel)
        .trim();
    final meta = <String>[
      if (complaint.reference.trim().isNotEmpty) complaint.reference.trim(),
      if (category.isNotEmpty) category,
    ].join('  ·  ');
    final updated = complaint.updatedAtDisplay.trim();

    return AppCard(
      onTap: () {
        vibrateNow();
        controller.selectComplaint(complaint);
        Get.toNamed(AppRoutes.complaintDetail, arguments: complaint.id);
      },
      borderRadius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconTile(
            icon: Icons.report_gmailerrorred_outlined,
            color: tokens.brandTint,
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  complaint.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.sp,
                    height: 1.3,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  4.h.heightBox(),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.muted, fontSize: 14.sp),
                  ),
                ],
                8.h.heightBox(),
                Row(
                  children: [
                    ComplaintStatusPill(status: complaint.status),
                    8.w.widthBox(),
                    Expanded(
                      child: Text(
                        updated.isEmpty ? '' : 'Updated $updated',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: tokens.faint, fontSize: 13.sp),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 6.w),
          Icon(Icons.chevron_right_rounded, color: tokens.faint),
        ],
      ),
    );
  }
}
