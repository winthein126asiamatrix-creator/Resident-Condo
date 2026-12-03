enum InvoiceStatus { paid,overdue, unpaid;
  static InvoiceStatus fromApi(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'paid' => InvoiceStatus.paid,
      'overdue' => InvoiceStatus.overdue,
      'unpaid' => InvoiceStatus.unpaid,
      _ => InvoiceStatus.unpaid,
    };
  }
 }

enum PaymentStatus { successful, failed, pendingVerification, unknown;
 static PaymentStatus fromApi(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'successful'|| 'paid' => PaymentStatus.successful,
      'failed' || 'declined' || 'error' || 'rejected' => PaymentStatus.failed,
      'pending_verification' => PaymentStatus.pendingVerification,
      _ => PaymentStatus.unknown,
    };
  }
 }
 enum ReceiptFileFormat { pdf, image }

 enum PaymentMethod { card, bankTransfer, digitalWallet, other }

 
enum InvoiceItemType {
  rent,
  condoFee,
  parking,
  utility,
  facility,
  service,
  storeFee,
  violation,
  lateFee,
  other,
}