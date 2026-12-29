import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:test/core/utils/app_dates.dart';
import 'package:test/core/utils/app_extensions.dart';
import 'package:test/core/utils/sized_box_extensions.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/theme/app_theme_tokens.dart';
import '../../../../core/utils/app_enum.dart';
import '../../../../core/utils/app_formatters.dart';
import '../../../../core/widgets/app_status_pill.dart';
import '../../domain/entities/invoice.dart';
import '../../domain/entities/invoice_list.dart';
import '../../domain/entities/payment_dashboard.dart';
import 'payment_status_badge.dart';

/// Shared invoice card used by the payment dashboard and invoice list.
///
/// The card renders the same invoice identity, total, due date, date-based
/// progress, status and payment summary everywhere; pages only decide what
/// happens on tap.
class InvoiceCard extends StatelessWidget {
  const InvoiceCard({
    super.key,
    required this.invoice,
    required this.currency,
    this.onTap,
    this.selectionControl,
    this.isSelected = false,
    this.enabled = true,
  });

  /// Builds the shared card from an invoice-list row.
  factory InvoiceCard.fromInvoiceListItem({
    Key? key,
    required InvoiceListItem invoice,
    VoidCallback? onTap,
    Widget? selectionControl,
    bool isSelected = false,
    bool enabled = true,
  }) {
    return InvoiceCard(
      key: key,
      invoice: RecentInvoice(id: invoice.id, invoiceNumber: invoice.invoiceNumber, billingPeriod: invoice.billingPeriod, totalAmount: invoice.totalAmount, status: invoice.status, hasPendingPayment: false,invoiceLabel: invoice.invoiceLabel,pendingPaymentReference: invoice.pendingPaymentReference,dueDate: invoice.dueDate,invoiceDate: invoice.invoiceDate),
      currency: invoice.currency,
      onTap: onTap,
      selectionControl: selectionControl,
      isSelected: isSelected,
      enabled: enabled,
    );
  }

  final RecentInvoice invoice;
  final String currency;
  final VoidCallback? onTap;

  /// Optional caller-owned checkbox/selection indicator; kept outside card tap.
  final Widget? selectionControl;

  /// Whether a selection indicator should show the selected visual state.
  final bool isSelected;

  /// When false, card tap is disabled without changing the card layout.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18.r),
      child: Container(
        padding: EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isSelected ? tokens.brand : tokens.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The effective scale already includes the resident's configured
            // font size and the device accessibility setting. Anything above
            // the default uses the compact layout.
            final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final tight = constraints.maxWidth < 300 || textScale > 1.0;
            return tight
                ? _buildStacked(context, tokens)
                : _buildWide(context, tokens);
          },
        ),
      ),
    );
  }

  /// Original layout, kept for the normal text sizes.
  Widget _buildWide(BuildContext context, AppThemeTokens tokens) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _icon(tokens),
            12.w.widthBox(),
            Expanded(child: _identity(tokens)),
            8.w.widthBox(),
            Flexible(child: _amount(context, tokens, stacked: false)),
            if (selectionControl != null) ...[
              10.w.widthBox(),
              selectionControl!,
            ],
            Icon(Icons.chevron_right_rounded, color: tokens.faint),
          ],
        ),
        16.h.heightBox(),
        _badges(tokens, wrap: false),
      ],
    );
  }

  /// Reorganized layout for large font sizes / accessibility scaling:
  /// the amount gets its own full-width row and the badges wrap.
  Widget _buildStacked(BuildContext context, AppThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _icon(tokens),
            12.w.widthBox(),
            Expanded(child: _identity(tokens)),
            if (selectionControl != null) ...[
              10.w.widthBox(),
              selectionControl!,
            ],
            Icon(Icons.chevron_right_rounded, color: tokens.faint),
          ],
        ),
        12.h.heightBox(),
        _amount(context, tokens, stacked: true),
        12.h.heightBox(),
        _badges(tokens, wrap: true),
      ],
    );
  }

  Widget _icon(AppThemeTokens tokens) => AppIconTile(
    icon: invoice.status == InvoiceStatus.paid
        ? Icons.receipt_long_rounded
        : Icons.receipt_long_outlined,
    color: tokens.brandTint,
  );

  Widget _identity(AppThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          invoice.invoiceNumber,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        4.h.heightBox(),
        Text(
          AppDates.format(invoice.invoiceDate ?? .now()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: tokens.muted, fontSize: 14.sp),
        ),
      ],
    );
  }

  Widget _amount(
    BuildContext context,
    AppThemeTokens tokens, {
    required bool stacked,
  }) {
    final due = invoice.dueDateLabel;
    final dueText = due.isEmpty
        ? ''
        : invoice.isOverdue
        ? 'Over Due $due'
        : 'Due $due';
    return Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          _money(invoice.totalAmount),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        if (dueText.isNotEmpty) ...[
          4.h.heightBox(),
          Text(
            dueText,
            textAlign: stacked ? TextAlign.start : TextAlign.end,
            style: TextStyle(
              color: invoice.isOverdue
                  ? AppStatusTone.overdue.labelOf(context)
                  : tokens.muted,
              fontSize: 14.sp,
            ),
          ),
        ],
      ],
    );
  }

  Widget _badges(AppThemeTokens tokens, {required bool wrap}) {
    final badges = <Widget>[
      _InvoiceBadge(
        label: invoice.status.label,
        tone: invoiceStatusTone(invoice.status),
      ),
      if (invoice.status == InvoiceStatus.unpaid && invoice.hasPendingPayment)
        _InvoiceBadge(label: 'In Progress', tone: AppStatusTone.inProgress),
    ];
    final label = invoice.invoiceLabel;
    if (wrap) {
      return Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ...badges,
          if (label.isNotEmpty)
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: tokens.mutedStrong,
              ),
            ),
        ],
      );
    }
    return Row(
      children: [
        badges.first,
        if (badges.length > 1) ...[10.w.widthBox(), badges.last],
        if (label.isNotEmpty) ...[
          10.w.widthBox(),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }

  String _money(double value) => currency.trim().isEmpty
      ? AppFormatters.currency(value)
      : AppFormatters.money(value, currency);
}

/// Status / progress chip with the card's existing outlined style.
class _InvoiceBadge extends StatelessWidget {
  const _InvoiceBadge({required this.label, required this.tone});

  final String label;
  final AppStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: tone.tintOf(context),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: tokens.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
          color: tone.labelOf(context),
        ),
      ),
    );
  }
}
/// The invoice's position between its issue date and due date.
///
/// This is deliberately separate from the payment completion percentage: a
/// fully paid invoice can still be early in its billing window.

