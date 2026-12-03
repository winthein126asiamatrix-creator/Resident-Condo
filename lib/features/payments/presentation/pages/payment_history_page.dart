import 'package:test/core/utils/app_enum.dart';
import 'package:test/core/utils/app_extensions.dart';
import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:test/features/payments/presentation/pages/payments_page.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/payment_list.dart';
import '../controllers/payment_controller.dart';
import '../widgets/payment_record_badge.dart';

class PaymentHistoryPage extends StatefulWidget {
  const PaymentHistoryPage({super.key});

  @override
  State<PaymentHistoryPage> createState() => _PaymentHistoryPageState();
}

class _PaymentHistoryPageState extends State<PaymentHistoryPage> {
  late final PaymentController controller = Get.find<PaymentController>();

  @override
  void initState() {
    super.initState();
    controller.loadPaymentList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppDetailAppBar(
        title: 'Payment history',
        subtitle: 'Every payment recorded on your account',
        actions: [
          IconButton(
            onPressed: () => controller.loadPaymentList(refresh: true),
            tooltip: 'Refresh payments',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Obx(() {
        final items = controller.paymentList;
        final loading = controller.isLoadingPaymentList.value;
        final error = controller.paymentListError.value;

        if (loading && items.isEmpty) {
          return Center(
            child: CircularProgressIndicator(
              key: const Key('payment-list-loading'),
            ),
          );
        }
        if (error != null && items.isEmpty) {
          return AppStateMessage(
            title: 'Unable to load payments',
            message: error,
            icon: Icons.payments_outlined,
            actionLabel: 'Try again',
            onAction: () => controller.loadPaymentList(refresh: true),
          );
        }
        if (items.isEmpty) {
          return AppStateMessage(
            title: 'No payment history',
            message: 'Completed payments will appear here.',
            icon: Icons.history_rounded,
          );
        }

        return RefreshIndicator(
          onRefresh: () => controller.loadPaymentList(refresh: true),
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollEndNotification &&
                  notification.metrics.extentAfter < 220) {
                controller.loadMorePayments();
              }
              return false;
            },
            child: ListView(
              key: const Key('payment-history-scroll'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                10,
                AppSpacing.gutter,
                32,
              ),
              children: [
                for (final group in _groupPaymentsByMonth(items)) ...[
                  _PaymentMonthHeader(title: group.label, count: group.count),
                  10.h.heightBox(),
                  for (final payment in group.payments)
                    Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: _PaymentHistoryCard(
                        payment: payment,
                        onTap: payment.hasValidId
                            ? () {
                                vibrateNow();
                                Get.toNamed(
                                  AppRoutes.paymentDetails,
                                  arguments: payment.id,
                                );
                              }
                            : null,
                      ),
                    ),
                  8.h.heightBox(),
                ],
                if (controller.isLoadingMorePayments.value) ...[
                  8.h.heightBox(),
                  Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ] else if (controller.paymentListError.value != null) ...[
                  8.h.heightBox(),
                  _LoadMoreError(
                    message: controller.paymentListError.value!,
                    onRetry: controller.loadMorePayments,
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// A month-year bucket of payment records for the grouped payment list.
class _PaymentMonthGroup {
  _PaymentMonthGroup({
    required this.label,
    required this.year,
    required this.month,
    required this.payments,
  });

  final String label;
  final int year;
  final int month;


  final List<PaymentListItem> payments;

  int get count => payments.length;
}

/// Section header for one month group: "December 2026" + "3 Payments".
class _PaymentMonthHeader extends StatelessWidget {
  const _PaymentMonthHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            color: tokens.ink,
            fontWeight: FontWeight.w800,
            fontSize: 16.sp,
          ),
        ),
        10.w.widthBox(),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: tokens.brandTint,
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: tokens.brand,
              fontSize: 11.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Groups payments by month + year.
///
/// Groups are sorted newest first; records within each group are sorted by
/// payment date descending. Missing/invalid dates are kept in a trailing
/// "Unknown date" group instead of being dropped. Order within equal dates is
/// preserved.
List<_PaymentMonthGroup> _groupPaymentsByMonth(List<PaymentListItem> items) {
  const undatedKey = '__undated__';
  final byKey = <String, _PaymentMonthGroup>{};

  for (final payment in items) {
    final paidAt = payment.paidAt;
    final key = paidAt == null ? undatedKey : '${paidAt.year}-${paidAt.month}';
    final existing = byKey[key];
    if (existing != null) {
      existing.payments.add(payment);
    } else {
      byKey[key] = _PaymentMonthGroup(
        label: paidAt == null
            ? AppDates.formatMonthYear(payment.submittedAt)
            : AppDates.formatMonthYear(paidAt),
        year: paidAt?.year ?? payment.submittedAt.year,
        month: paidAt?.month ?? payment.submittedAt.month,
        payments: <PaymentListItem>[payment],
      );
    }
  }

  for (final group in byKey.values) {
    _sortPaymentsByDateDescending(group.payments);
  }

  final groups = byKey.values.toList();
  groups.sort((a, b) {
    if (a.year != b.year) return b.year.compareTo(a.year);
    return b.month.compareTo(a.month);
  });
  return groups;
}

/// Stable sort: newest [PaymentListItem.paidAt] first; nulls last; original
/// order kept for equal dates.
void _sortPaymentsByDateDescending(List<PaymentListItem> payments) {
  final indexed = <_IndexedPayment>[
    for (var i = 0; i < payments.length; i++)
      _IndexedPayment(index: i, payment: payments[i]),
  ];
  indexed.sort((a, b) {
    final cmp = _comparePaymentsByDateDescending(a.payment, b.payment);
    if (cmp != 0) return cmp;
    return a.index.compareTo(b.index);
  });
  payments
    ..clear()
    ..addAll(indexed.map((entry) => entry.payment));
}

int _comparePaymentsByDateDescending(PaymentListItem a, PaymentListItem b) {
  final aDate = a.paidAt;
  final bDate = b.paidAt;
  if (aDate == null && bDate == null) return 0;
  if (aDate == null) return 1; // nulls last
  if (bDate == null) return -1;
  return bDate.compareTo(aDate); // newest first
}

class _IndexedPayment {
  const _IndexedPayment({required this.index, required this.payment});

  final int index;
  final PaymentListItem payment;
}

class _PaymentHistoryCard extends StatelessWidget {
  const _PaymentHistoryCard({required this.payment, this.onTap});

  final PaymentListItem payment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final failed = payment.status == PaymentStatus.failed;
    final amount = payment.currency.trim().isEmpty
        ? AppFormatters.currency(payment.amount)
        : AppFormatters.money(payment.amount, payment.currency);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: tokens.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              failed ? Icons.error_rounded : Icons.check_circle_rounded,
            ),
            10.w.widthBox(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    payment.paymentNumber.trim().isEmpty
                        ? 'Payment'
                        : payment.paymentNumber,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (payment.invoiceNumber.trim().isNotEmpty) ...[
                    3.h.heightBox(),
                    Text(
                      payment.invoiceNumber,
                      style: TextStyle(
                        color: tokens.mutedStrong,
                        fontSize: 12.sp,
                      ),
                    ),
                  ],
                  4.h.heightBox(),
                  Text(
                    [
                      if (payment.paidAtLabel.isNotEmpty) payment.paidAtLabel,
                      if (payment.paymentMethodLabel.isNotEmpty)
                        payment.paymentMethodLabel,
                    ].join(' · '),
                    style: TextStyle(color: tokens.muted, fontSize: 11.sp),
                  ),
                  if (payment.transactionReference.trim().isNotEmpty) ...[
                    3.h.heightBox(),
                    Text(
                      payment.transactionReference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.faint, fontSize: 11.sp),
                    ),
                  ],
                ],
              ),
            ),
            10.w.widthBox(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                6.h.heightBox(),
                // if (parsed != null)
                //   PaymentRecordBadge(status: parsed)
                // else
                  StatusPill(
                    label: payment.status.label,
                    color: tokens.muted,
                  ),
              ],
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: tokens.faint),
          ],
        ),
      ),
    );
  }
}


class _LoadMoreError extends StatelessWidget {
  const _LoadMoreError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppPalette.danger.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppPalette.danger.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 16, color: AppPalette.danger),
          8.w.widthBox(),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: tokens.mutedStrong, fontSize: 11.sp),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _CacheNotice extends StatelessWidget {
  const _CacheNotice({required this.updatedAt});

  final String updatedAt;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 15, color: tokens.muted),
          8.w.widthBox(),
          Expanded(
            child: Text(
              updatedAt.isEmpty
                  ? 'Showing saved payments'
                  : 'Showing saved payments · Updated $updatedAt',
              style: TextStyle(color: tokens.muted, fontSize: 11.sp),
            ),
          ),
        ],
      ),
    );
  }
}
