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