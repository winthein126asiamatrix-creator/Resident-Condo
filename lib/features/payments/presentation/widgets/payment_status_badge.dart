import 'package:flutter/material.dart';

import '../../../../core/theme/app_status_colors.dart';
import '../../../../core/utils/app_enum.dart';
import '../../../../core/utils/app_extensions.dart';
import '../../../../core/widgets/app_status_pill.dart';

/// Semantic status tone for a billed invoice.
AppStatusTone invoiceStatusTone(InvoiceStatus status) => switch (status) {
  InvoiceStatus.paid => AppStatusTone.paid,
  InvoiceStatus.overdue => AppStatusTone.overdue,
  InvoiceStatus.unpaid => AppStatusTone.unpaid,
};

/// Semantic status tone for a settled payment record.
AppStatusTone paymentStatusTone(PaymentStatus status) => switch (status) {
  PaymentStatus.successful => AppStatusTone.paid,
  PaymentStatus.failed => AppStatusTone.failed,
  PaymentStatus.pendingVerification => AppStatusTone.pending,
  PaymentStatus.unknown => AppStatusTone.neutral,
};

class PaymentStatusBadge extends StatelessWidget {
  const PaymentStatusBadge({required this.status, super.key});

  final InvoiceStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = invoiceStatusTone(status);
    return AppStatusPill(
      label: status.label,
      color: tone.fill,
      textColor: Colors.white,
    );
  }
}

class PaymentStatusBadges extends StatelessWidget {
  const PaymentStatusBadges({
    required this.status,
    super.key,
  });

  final InvoiceStatus status;

  @override
  Widget build(BuildContext context) {
    return PaymentStatusBadge(status: status);
  }
}
