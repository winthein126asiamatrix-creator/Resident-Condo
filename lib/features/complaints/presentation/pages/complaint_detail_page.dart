import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/app_form_field.dart';
import '../../../../core/widgets/app_primary_action.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../../../core/widgets/app_step_progress.dart';
import '../../domain/entities/complaint.dart';
import '../controllers/complaint_controller.dart';
import '../widgets/complaint_widgets.dart';

class ComplaintDetailPage extends StatefulWidget {
  const ComplaintDetailPage({required this.complaintId, super.key});

  final int complaintId;

  @override
  State<ComplaintDetailPage> createState() => _ComplaintDetailPageState();
}

class _ComplaintDetailPageState extends State<ComplaintDetailPage> {
  ComplaintController get controller => Get.find<ComplaintController>();

  @override
  void initState() {
    super.initState();
    final existing = _findExisting();
    if (existing != null) {
      controller.selectComplaint(existing);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.loadComplaintDetail(widget.complaintId);
    });
  }

  Complaint? _findExisting() {
    for (final item in controller.complaints) {
      if (item.id == widget.complaintId) return item;
    }
    return null;
  }

  Future<void> _refresh() {
    return controller.loadComplaintDetail(
      widget.complaintId,
      forceRefresh: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final current = controller.selectedComplaint.value;
      if (current == null) {
        final detailError = controller.detailError.value;
        final loading = controller.isLoadingDetail.value || detailError == null;
        return Scaffold(
          appBar: AppDetailAppBar(title: 'Complaint'),
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : AppStateMessage(
                  title: 'Unable to load complaint',
                  message: detailError,
                  icon: Icons.report_problem_outlined,
                  actionLabel: 'Try again',
                  onAction: _refresh,
                ),
        );
      }
      final tokens = AppThemeTokens.of(context);
      final colorScheme = Theme.of(context).colorScheme;
      final category = controller
          .categoryLabelFor(current.categoryCode, current.categoryLabel)
          .trim();
      final categoryText = category.isNotEmpty
          ? category
          : (current.categoryCode.trim().isNotEmpty
                ? current.categoryCode.trim()
                : '-');
      final location = current.location.trim();
      final assigned = current.assignedTo?.trim() ?? '';
      final resolution = current.resolution?.trim() ?? '';
      final description = current.description.trim();
      final createdAt = current.createdAtDisplay.trim();
      final history = current.statusHistory;
      final withdrawnEntry =
          current.status == ComplaintStatus.withdrawn &&
              history.isNotEmpty &&
              history.last.newStatus == ComplaintStatus.withdrawn
          ? history.last
          : null;
      final timelineEntries = withdrawnEntry == null
          ? history
          : history.sublist(0, history.length - 1);

      return Scaffold(
        appBar: AppDetailAppBar(title: 'Complaint'),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            key: const Key('complaint-detail-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.pageTop,
              AppSpacing.gutter,
              AppSpacing.pageBottom,
            ),
            children: [
              if (controller.detailError.value != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: colorScheme.error.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    controller.detailError.value!,
                    style: TextStyle(color: colorScheme.error, fontSize: 14.sp),
                  ),
                ),
                12.h.heightBox(),
              ],
              AppHeroPanel(
                icon: Icons.report_gmailerrorred_rounded,
                title: 'Complaint',
                subtitle: current.subject,
                trailing: ComplaintStatusPill(status: current.status),
              ),
              18.h.heightBox(),
              AppSectionCard(
                title: 'Details',
                child: Column(
                  children: [
                    if (current.reference.trim().isNotEmpty)
                      AppLabelValueRow(
                        label: 'Reference',
                        value: current.reference.trim(),
                      ),
                    AppLabelValueRow(label: 'Category', value: categoryText),
                    if (location.isNotEmpty)
                      AppLabelValueRow(label: 'Location', value: location),
                    if (createdAt.isNotEmpty)
                      AppLabelValueRow(label: 'Filed', value: createdAt),
                    AppLabelValueRow(
                      label: 'Assigned staff',
                      value: assigned.isNotEmpty ? assigned : 'Not assigned',
                    ),
                    AppLabelValueRow(
                      label: 'Last updated',
                      value: current.updatedAtDisplay.trim().isEmpty
                          ? '-'
                          : current.updatedAtDisplay.trim(),
                    ),
                  ],
                ),
              ),
              16.h.heightBox(),
              AppSectionCard(
                title: 'Description',
                child: Text(
                  description.isNotEmpty ? description : '-',
                  style: TextStyle(
                    color: tokens.mutedStrong,
                    fontSize: 15.sp,
                    height: 1.45,
                  ),
                ),
              ),
              if (resolution.isNotEmpty) ...[
                16.h.heightBox(),
                AppSectionCard(
                  title: 'Resolution',
                  child: Text(
                    resolution,
                    style: TextStyle(
                      color: tokens.ink,
                      fontSize: 15.sp,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              18.h.heightBox(),
              AppSectionHeader(
                title: 'Conversation',
                count: current.comments.length,
              ),
              10.h.heightBox(),
              if (current.comments.isEmpty && controller.isLoadingDetail.value)
                AppCard(
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      10.w.widthBox(),
                      Expanded(
                        child: Text(
                          'Loading conversation...',
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 14.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (current.comments.isEmpty)
                AppCard(
                  child: Text(
                    'No messages yet.',
                    style: TextStyle(color: tokens.muted, fontSize: 14.sp),
                  ),
                )
              else
                for (final comment in current.comments)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CommentTile(
                      comment: comment,
                      isOwn:
                          controller.currentUserId != null &&
                          comment.authorId == controller.currentUserId,
                    ),
                  ),
              if (current.canComment) ...[
                10.h.heightBox(),
                _MessageBox(controller: controller, complaint: current),
              ],
              if (current.canWithdraw) ...[
                16.h.heightBox(),
                AppOutlinedButton(
                  key: const Key('withdraw-complaint'),
                  label: 'Withdraw complaint',
                  icon: Icons.undo_rounded,
                  isLoading: controller.isWithdrawing.value,
                  foregroundColor: colorScheme.error,
                  onPressed: controller.isWithdrawing.value
                      ? null
                      : () => _withdraw(context, current),
                ),
              ],
              20.h.heightBox(),
              if (history.isNotEmpty)
                AppProgressTimeline(
                  title: 'Status history',
                  currentIndex: timelineEntries.isEmpty
                      ? -1
                      : timelineEntries.length - 1,
                  steps: timelineEntries
                      .map(_historyStep)
                      .toList(growable: false),
                  terminal: withdrawnEntry == null
                      ? null
                      : AppProgressTerminal(
                          label: 'Withdrawn',
                          subtitle: _historySubtitle(withdrawnEntry),
                        ),
                )
              else
                AppSectionCard(
                  title: 'Status history',
                  child: Text(
                    'No status changes yet.',
                    style: TextStyle(color: tokens.muted, fontSize: 14.sp),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  AppProgressStep _historyStep(ComplaintStatusHistory entry) {
    final previous = entry.previousStatus;
    return AppProgressStep(
      title: previous == null
          ? entry.newStatus.label
          : '${previous.label} \u2192 ${entry.newStatus.label}',
      subtitle: _historySubtitle(entry),
    );
  }

  String? _historySubtitle(ComplaintStatusHistory entry) {
    final parts = <String>[
      if (entry.createdAtDisplay.trim().isNotEmpty)
        entry.createdAtDisplay.trim(),
      if (entry.changedBy.trim().isNotEmpty) entry.changedBy.trim(),
      if ((entry.note ?? '').trim().isNotEmpty) entry.note!.trim(),
    ];
    return parts.isEmpty ? null : parts.join('\n');
  }

  Future<void> _withdraw(BuildContext context, Complaint current) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Withdraw complaint?',
      message:
          'Complaint ${current.reference} will be closed and cannot be reopened.',
      confirmLabel: 'Withdraw',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final updated = await controller.withdraw(current);
    if (!context.mounted) return;
    showAppFeedback(
      context,
      title: updated == null ? 'Unable to withdraw' : 'Complaint withdrawn',
      message: updated == null
          ? (controller.errorMessage.value ?? 'Please try again.')
          : '${updated.reference} is now closed.',
      isError: updated == null,
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, required this.isOwn});

  final ComplaintComment comment;
  final bool isOwn;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final author = comment.authorName.trim();
    final role = comment.authorRole.trim();
    final posted = comment.createdAtDisplay.trim();
    return Align(
      alignment: isOwn ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isOwn ? tokens.brandTint : tokens.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: isOwn ? tokens.brand : tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      author.isEmpty ? 'Unknown' : author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.sp,
                      ),
                    ),
                  ),
                  if (posted.isNotEmpty) ...[
                    8.w.widthBox(),
                    Text(
                      posted,
                      style: TextStyle(color: tokens.faint, fontSize: 13.sp),
                    ),
                  ],
                ],
              ),
              if (role.isNotEmpty) ...[
                3.h.heightBox(),
                Text(
                  role,
                  style: TextStyle(color: tokens.muted, fontSize: 13.sp),
                ),
              ],
              8.h.heightBox(),
              Text(
                comment.message,
                style: TextStyle(
                  color: tokens.mutedStrong,
                  fontSize: 14.sp,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBox extends StatefulWidget {
  const _MessageBox({required this.controller, required this.complaint});

  final ComplaintController controller;
  final Complaint complaint;

  @override
  State<_MessageBox> createState() => _MessageBoxState();
}

class _MessageBoxState extends State<_MessageBox> {
  final TextEditingController _message = TextEditingController();

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppTextField(
          fieldKey: const Key('complaint-message-field'),
          label: 'Reply to the team',
          controller: _message,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          hint: 'Write a message...',
        ),
        10.h.heightBox(),
        AppPrimaryAction(
          key: const Key('send-complaint-message'),
          onPressed: widget.controller.isSendingComment.value ? null : _send,
          isLoading: widget.controller.isSendingComment.value,
          label: widget.controller.isSendingComment.value
              ? 'Sending...'
              : 'Send message',
          icon: Icons.send_rounded,
        ),
      ],
    );
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty) {
      showAppFeedback(
        context,
        title: 'Message not sent',
        message: 'Write a message before sending.',
        isError: true,
      );
      return;
    }
    if (text.length > 1000) {
      showAppFeedback(
        context,
        title: 'Message not sent',
        message: 'Messages must be 1000 characters or fewer.',
        isError: true,
      );
      return;
    }
    final updated = await widget.controller.addComment(widget.complaint, text);
    if (!mounted) return;
    if (updated != null) {
      _message.clear();
      showAppFeedback(
        context,
        title: 'Message sent',
        message: 'The community team will reply here.',
        isError: false,
      );
    } else {
      showAppFeedback(
        context,
        title: 'Unable to send',
        message: widget.controller.errorMessage.value ?? 'Please try again.',
        isError: true,
      );
    }
  }
}
