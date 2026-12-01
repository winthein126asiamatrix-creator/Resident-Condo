import '../../../../core/utils/app_dates.dart';
import '../../../../core/utils/app_enum.dart';
import 'invoice.dart';
import 'payment.dart';

/// The fee types the payment dashboard reports its breakdown under.
abstract final class PaymentFeeType {
  static const String monthlyRent = 'monthly_rent';
  static const String monthlyCondoFee = 'monthly_condo_fee';
  static const String otherFees = 'other_fees';
}

/// `GET /api/v1/payments/dashboard`.
class PaymentDashboard {
  const PaymentDashboard({
    required this.outstandingBalance,
    required this.feeSummary,
    required this.paymentStatistics,
    required this.invoiceSummary,
    required this.recentInvoices,
    required this.recentPayments,
  });

  final OutstandingBalance outstandingBalance;
  final List<FeeSummary> feeSummary;
  final PaymentStatistics paymentStatistics;
  final InvoiceSummary invoiceSummary;
  final List<RecentInvoice> recentInvoices;
  final List<RecentPayment> recentPayments;

  FeeSummary? feeFor(String feeType) {
    for (final fee in feeSummary) {
      if (fee.feeType == feeType) {
        return fee;
      }
    }
    return null;
  }
}

class CachedPaymentDashboard {
  const CachedPaymentDashboard({
    required this.dashboard,
    required this.updatedAt,
  });

  final PaymentDashboard dashboard;
  final DateTime updatedAt;
}

class OutstandingBalance {
  const OutstandingBalance({required this.amount, required this.currency});

  final double amount;
  final String currency;
}

class FeeSummary {
  const FeeSummary({
    required this.feeType,
    required this.label,
    required this.amount,
  });

  final String feeType;
  final String label;
  final double amount;
}

class PaymentStatistics {
  const PaymentStatistics({
    required this.currentMonthDue,
    required this.lastPayment,
    required this.paidThisYear,
  });

  final double currentMonthDue;
  final double lastPayment;
  final double paidThisYear;
}

class InvoiceSummary {
  const InvoiceSummary({
    required this.total,
    required this.unpaid,
    required this.paid,
  });

  final int total;
  final int unpaid;
  final int paid;

  
}

class RecentInvoice {
  const RecentInvoice({
    required this.id,
    required this.invoiceNumber,
    required this.billingPeriod,
    required this.totalAmount,
    required this.status,
    this.invoiceDate,
    this.dueDate,
    required this.hasPendingPayment,
    this.pendingPaymentReference,
    required this.invoiceLabel
  });

  final int id;
  final String invoiceNumber;
  final String billingPeriod;
  final double totalAmount;
  final InvoiceStatus status;
  final DateTime? invoiceDate;
  final DateTime? dueDate;
  final bool hasPendingPayment;
  final String? pendingPaymentReference;
  final String invoiceLabel;


  /// `2026-09` renders as `September 2026`, the same way the rest of the
  /// payment screens read a billing period.
  String get billingPeriodLabel {
    final raw = billingPeriod.trim();
    if (raw.isEmpty) {
      return '';
    }
    final normalized = raw.length == 7 ? '$raw-01' : raw;
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) {
      return raw;
    }
    return AppDates.formatMonthYear(parsed);
  }

  String get dueDateLabel => dueDate == null ? '' : AppDates.format(dueDate!);

  bool get isOverdue => isInvoiceOverdue(
    dueDate: dueDate,
    status: status,
  );
}

class RecentPayment {
  const RecentPayment({
    required this.id,
    required this.paymentNumber,
    required this.amount,
    required this.currency,
    required this.paidAt,
    required this.status,
    required this.invoiceNumber,
  });

  final int id;
  final String paymentNumber;
  final double amount;
  final String currency;
  final DateTime? paidAt;
  final PaymentStatus status;
  final String invoiceNumber;



  String get paidAtLabel => paidAt == null ? '' : AppDates.format(paidAt!);

}
