import 'dart:ui';


import 'app_enum.dart';

extension InvoiceStatusLabel on InvoiceStatus {
  String get label => switch (this) {
    InvoiceStatus.paid => 'Paid',
    InvoiceStatus.overdue => 'Overdue',
    InvoiceStatus.unpaid => 'Unpaid',
  };

  Color get color => switch (this) {
    InvoiceStatus.paid => const Color(0xFF087F5B),
    InvoiceStatus.overdue => const Color(0xFFC2410C),
    InvoiceStatus.unpaid => const Color(0xFF9A5B13),
  };
}


extension PaymentStatusX on PaymentStatus {
  String get label => switch (this) {
    PaymentStatus.successful => 'Paid',
    PaymentStatus.failed => 'Failed',
    PaymentStatus.pendingVerification => 'In Progress',
    PaymentStatus.unknown => 'Unknown',
  };

  Color get color => switch (this) {
    PaymentStatus.successful => const Color(0xFF087F5B),
    PaymentStatus.failed => const Color(0xFFC2410C),
    PaymentStatus.pendingVerification => const Color(0xFFB45309),
    PaymentStatus.unknown => const Color(0xFF6B7280),
  };
}

extension PaymentMethodLabel on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.card:
        return 'Credit / Debit Card';
      case PaymentMethod.bankTransfer:
        return 'Bank Transfer';
      case PaymentMethod.digitalWallet:
        return 'Digital Wallet';
      case PaymentMethod.other:
        return 'Other';
    }
  }
}

extension InvoiceItemTypeLabel on InvoiceItemType {
  String get label {
    switch (this) {
      case InvoiceItemType.rent:
        return 'Monthly Rent';
      case InvoiceItemType.condoFee:
        return 'Monthly Condo Fee';
      case InvoiceItemType.parking:
        return 'Parking Fee';
      case InvoiceItemType.utility:
        return 'Utility Fee';
      case InvoiceItemType.facility:
        return 'Facility Fee';
      case InvoiceItemType.service:
        return 'Service Fee';
      case InvoiceItemType.storeFee:
        return 'Store Fee';
      case InvoiceItemType.violation:
        return 'Violation Fine';
      case InvoiceItemType.lateFee:
        return 'Late Fee';
      case InvoiceItemType.other:
        return 'Other Fee';
    }
  }

  String get shortLabel {
    switch (this) {
      case InvoiceItemType.rent:
        return 'Rent';
      case InvoiceItemType.condoFee:
        return 'Condo fee';
      case InvoiceItemType.parking:
        return 'Parking';
      case InvoiceItemType.utility:
        return 'Utilities';
      case InvoiceItemType.facility:
        return 'Facility';
      case InvoiceItemType.service:
        return 'Service';
      case InvoiceItemType.storeFee:
        return 'Store';
      case InvoiceItemType.violation:
        return 'Fine';
      case InvoiceItemType.lateFee:
        return 'Late fee';
      case InvoiceItemType.other:
        return 'Other';
    }
  }

  /// Fee types that belong to the management company rather than the landlord.
  bool get isManagementCharge => this != InvoiceItemType.rent;
}

