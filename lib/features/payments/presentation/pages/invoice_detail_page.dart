import 'package:test/core/utils/app_extensions.dart';
import 'package:test/core/utils/haptics.dart';
import 'package:test/core/utils/sized_box_extensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_enum.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_detail_app_bar.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/app_state_message.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/invoice_detail.dart';
import '../controllers/payment_controller.dart';
import '../widgets/payment_status_badge.dart';

/// Invoice detail for either an API-loaded invoice or a legacy ledger invoice.
///
/// The invoice list only passes an id, so the page loads
/// `GET /api/v1/payments/invoices/{id}` and never builds a detail screen from a
/// cached list row. The payment dashboard's existing flows still hand over a
/// fully loaded [Invoice], which keeps that behaviour unchanged.
class InvoiceDetailPage extends StatefulWidget {
  const InvoiceDetailPage({this.invoice, this.invoiceId, super.key})
    : assert(invoice == null || invoiceId == null);

  final Invoice? invoice;
  final int? invoiceId;

  @override
  State<InvoiceDetailPage> createState() => _InvoiceDetailPageState();
}

class _InvoiceDetailPageState extends State<InvoiceDetailPage> {
  late final PaymentController controller = Get.find<PaymentController>();

  @override
  void initState() {
    super.initState();
    final id = widget.invoiceId;
    if (id != null && id > 0) {
      controller.loadInvoiceDetail(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() => _buildApi(context));
  }

  Widget _buildApi(BuildContext context) {
    final id = widget.invoiceId;
    final detail = controller.invoiceDetail.value;
    final loading = controller.isLoadingInvoiceDetail.value;
    final error = controller.invoiceDetailError.value;

    if (detail == null || (id != null && detail.id != 0 && detail.id != id)) {
      return Scaffold(
        appBar: AppDetailAppBar(
          title: 'Invoice details',
          actions: [
            IconButton(
              onPressed: id == null
                  ? null
                  : () => controller.loadInvoiceDetail(id),
              tooltip: 'Refresh invoice',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: loading
            ? Center(child: CircularProgressIndicator())
            : AppStateMessage(
                title: 'Unable to load invoice',
                message: error ?? 'This invoice is not available right now.',
                icon: Icons.receipt_long_outlined,
                actionLabel: 'Try again',
                onAction: id == null
                    ? null
                    : () => controller.loadInvoiceDetail(id),
              ),
      );
    }

    return _DetailScaffold(
      view: _InvoiceView.fromApi(detail),
      controller: controller,
    );
  }
}

class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({
    required this.view,
    required this.controller,
  });

  final _InvoiceView view;
  final PaymentController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Scaffold(
      appBar: AppDetailAppBar(title: 'Invoice details'),
      body: ListView(
        key: const Key('invoice-detail-scroll'),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.pageTop,
          AppSpacing.gutter,
          32,
        ),
        children: [
          _InvoiceHero(view: view),
          20.h.heightBox(),
          AppSectionCard(
            title: 'Invoice information',
            child: Column(
              children: [
                AppLabelValueRow(
                  label: 'Invoice number',
                  value: view.invoiceNumber,
                ),
                 Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Divider(color: tokens.brandTint),
                  ),
                AppLabelValueRow(
                  label: 'Billing period',
                  value: view.billingPeriod,
                ),
                 Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Divider(color: tokens.brandTint),
                  ),
                if (view.unitLabel.isNotEmpty)...[
                  AppLabelValueRow(label: 'Unit', value: view.unitLabel),
                   Padding(
                     padding: const EdgeInsets.symmetric(vertical: 6.0),
                     child: Divider(color: tokens.brandTint),
                   ),
                ],
                 
                if (view.invoiceDateLabel.isNotEmpty)...[
                  AppLabelValueRow(
                    label: 'Invoice date',
                    value: view.invoiceDateLabel,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Divider(color: tokens.brandTint),
                  ),
                ],
                  
                if (view.dueDateLabel.isNotEmpty)...[
                  AppLabelValueRow(label: 'Due date', value: view.dueDateLabel),
                   Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Divider(color: tokens.brandTint),
                  ),
                ],
                
                AppLabelValueRow(
                  label: 'Status',
                  value: view.status.label
                 // valueWidget: PaymentStatusBadge(status: view.status),
                ),
              ],
            ),
          ),
          16.h.heightBox(),
          AppSectionCard(
            title: 'Breakdown',
            subtitle: 'Every charge is billed and paid separately.',
            child: Column(
              children: [
                for (final item in view.items)
                  _ItemLine(item: item, currency: view.currency),
                8.h.heightBox(),
                Divider(color: tokens.brandTint,),
                8.h.heightBox(),
                AppLabelValueRow(
                  label: 'Invoice total',
                  value: view.money(view.totalAmount),
                  emphasize: true,
                ),
              ],
            ),
          ),
          18.h.heightBox(),
          if (view.payableInvoice != null && !view.hasPendingPayment)
            FilledButton.icon(
              key: const Key('invoice-pay-selected'),
              onPressed: () {
                vibrateNow();
                controller.selectInvoice(view.payableInvoice!);
                Get.toNamed(AppRoutes.paymentMethod);
              },
              label: const Text('Continue to Payment'),
              style: FilledButton.styleFrom(
                backgroundColor: tokens.brand,
                foregroundColor: tokens.onBrand,
                minimumSize: const Size.fromHeight(52),
              ),
            )
          else
            _PaidCard(view: view),
        ],
      ),
    );
  }
}

/// The fields the detail screen renders, independent of where they came from.
///
/// [payableInvoice] is the entity the existing payment selection flow expects;
/// it is null for an invoice that has nothing left to pay.
class _InvoiceView {
  const _InvoiceView({
    required this.invoiceNumber,
    required this.billingPeriod,
    required this.unitLabel,
    required this.invoiceDateLabel,
    required this.dueDateLabel,
    required this.status,
    required this.currency,
    required this.totalAmount,
    required this.paidAmount,
    required this.items,
    required this.payableInvoice,
    this.paidDateLabel, required this.hasPendingPayment, this.pendingPaymentReference,
  });

  factory _InvoiceView.fromApi(InvoiceDetail detail) {
    final payable = detail.toInvoice();
    return _InvoiceView(
      invoiceNumber: detail.invoiceNumber,
      billingPeriod: detail.billingPeriodLabel,
      unitLabel: detail.unit?.label ?? '',
      invoiceDateLabel: detail.invoiceDateLabel,
      dueDateLabel: detail.dueDateLabel,
      status: detail.invoiceStatus,
      currency: detail.currency,
      totalAmount: detail.totalAmount,
      paidAmount: detail.paidAmount,
      paidDateLabel: detail.paidDateLabel.isEmpty ? null : detail.paidDateLabel,
      payableInvoice: payable.isPayable ? payable : null,
      items: detail.items
          .map(
            (item) => _ItemView(
              title: item.name.trim().isNotEmpty
                  ? item.name
                  : invoiceItemTypeFromApi(item.feeType).label,
              description: item.description,
              amount: item.amount,
              isPaid: item.isPaid,
              isMandatory: item.isMandatory,
              isPayable: item.isPayable,
              isZero: item.amount <= 0,
              status: item.status,
              paidDateLabel: item.paidDateLabel,
            ),
          )
          .toList(growable: false), hasPendingPayment: detail.hasPendingPayment,
    );
  }

  final String invoiceNumber;
  final String billingPeriod;
  final String unitLabel;
  final String invoiceDateLabel;
  final String dueDateLabel;
  final String? paidDateLabel;
  final InvoiceStatus status;
  final String currency;
  final double totalAmount;
  final double paidAmount;
  final List<_ItemView> items;
  final Invoice? payableInvoice;
  final bool hasPendingPayment;
  final String? pendingPaymentReference;

  String money(double value) => currency.trim().isEmpty
      ? AppFormatters.currency(value)
      : AppFormatters.money(value, currency);
}

class _ItemView {
  const _ItemView({
    required this.title,
    required this.description,
    required this.amount,
    required this.isPaid,
    required this.isMandatory,
    required this.isPayable,
    required this.isZero,
    required this.status,
    required this.paidDateLabel,
  });

  final String title;
  final String description;
  final double amount;
  final bool isPaid;
  final bool isMandatory;
  final bool isPayable;
  final bool isZero;
  final String status;
  final String paidDateLabel;

  String get statusLabel {
    final raw = status.trim();
    if (raw.isEmpty) {
      if (isPaid) return 'Paid';
      if (isPayable) return 'Payable';
      return '';
    }
    final normalized = raw.replaceAll('_', ' ');
    return '${normalized[0].toUpperCase()}${normalized.substring(1)}';
  }
}

class _InvoiceHero extends StatelessWidget {
  const _InvoiceHero({required this.view});
  final _InvoiceView view;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.brand,
        borderRadius: BorderRadius.circular(22.r),
        boxShadow: tokens.heroShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AMOUNT DUE',
                  style: TextStyle(
                    color: tokens.brandOnDark,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              PaymentStatusBadge(status: view.status,backgroundColor: Colors.white.withValues(alpha: 0.3)),
            ],
          ),
          14.h.heightBox(),
          Text(
            view.money(view.totalAmount),
            style: TextStyle(
              color: tokens.onBrand,
              fontSize: 32.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          5.h.heightBox(),
          Text(
            '${view.invoiceNumber} · ${view.billingPeriod}',
            style: TextStyle(color: tokens.brandOnDarkMuted, fontSize: 14.sp),
          ),
        ],
      ),
    );
  }
}

class _ItemLine extends StatelessWidget {
  const _ItemLine({required this.item, required this.currency});
  final _ItemView item;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final description = item.description.trim();
    final showDescription =
        description.isNotEmpty &&
        description.toLowerCase() != item.title.toLowerCase();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
         
          
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 10.w,
                  height: 10.h,
                  decoration: BoxDecoration(
                    shape: BoxShape.rectangle,
                    color: tokens.brand,
                  ),
                ),
                10.w.widthBox(),
                // Flexible so long titles and descriptions wrap at large
                // font sizes instead of overflowing the row.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: item.isPaid ? tokens.muted : tokens.ink,
                          decoration: item.isPaid
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (showDescription) ...[
                        2.h.heightBox(),
                        Text(
                          description,
                          style: TextStyle(
                            color: tokens.muted,
                            fontSize: 14.sp,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          10.w.widthBox(),
          Text(
            item.isZero ? 'No charge' : _money(item.amount, currency),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: item.isPaid ? tokens.muted : tokens.ink,
            ),
          ),
        ],
      ),
    );
  }

  String _money(double value, String currency) => currency.trim().isEmpty
      ? AppFormatters.currency(value)
      : AppFormatters.money(value, currency);
}


class _PaidCard extends StatelessWidget {
  const _PaidCard({required this.view});
  final _InvoiceView view;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: tokens.brandTint,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: tokens.brandSoft,
            child: const Icon(Icons.check_rounded),
          ),
          12.w.widthBox(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                   view.hasPendingPayment? "Payment In Progress":
                  'Paid in full',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                4.h.heightBox(),
              if(!view.hasPendingPayment)  Text(
                 
                  view.paidDateLabel == null || view.paidDateLabel!.isEmpty
                      ? 'Payment complete'
                      : 'Paid on ${view.paidDateLabel}',
                  style: TextStyle(color: tokens.mutedStrong, fontSize: 14.sp),
                ),
              ],
            ),
          ),

        ],
      ),
    );
  }
}
