import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/utils/app_enum.dart';
import 'package:test/features/payments/domain/entities/invoice.dart';
import 'package:test/features/payments/domain/entities/invoice_list.dart';
import 'package:test/features/payments/presentation/controllers/payment_controller.dart';

InvoiceListItem item({
  required int id,
  required String number,
  double remaining = 100,
  InvoiceStatus status = InvoiceStatus.unpaid,
  DateTime? dueDate,
  double total = 100,
  double paid = 0,
}) {
  return InvoiceListItem(
    id: id,
    invoiceNumber: number,
    billingPeriod: '2026-12',
    totalAmount: total,
    paidAmount: paid,
    remainingAmount: remaining,
    currency: 'USD',
    status: status,
    dueDate: dueDate,
    hasPendingPayment: false,
    invoiceLabel: '',
  );
}

void main() {
  // Reference "today" for deterministic overdue checks. `isInvoiceOverdue`
  // compares date-only against DateTime.now(); use far-future/past dates.
  final past = DateTime(2000, 1, 1); // definitely before today
  final future = DateTime(2999, 1, 1); // definitely after today
  final today = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );

  group('isPayableInvoiceListItem', () {
    test('unpaid with outstanding balance is payable', () {
      expect(PaymentController.isPayableInvoiceListItem(item(id: 1, number: 'A')), isTrue);
    });

    test('paid invoice excluded', () {
      expect(
        PaymentController.isPayableInvoiceListItem(
          item(id: 1, number: 'A', status: InvoiceStatus.paid, remaining: 0),
        ),
        isFalse,
      );
    });

    test('zero outstanding excluded even if status not paid', () {
      expect(
        PaymentController.isPayableInvoiceListItem(
          item(id: 1, number: 'A', status: InvoiceStatus.unpaid, remaining: 0),
        ),
        isFalse,
      );
    });

    test('negative outstanding excluded', () {
      expect(
        PaymentController.isPayableInvoiceListItem(item(id: 1, number: 'A', remaining: -5)),
        isFalse,
      );
    });
  });

  group('isInvoiceOverdue reuse', () {
    test('due_date < today && outstanding>0 => overdue', () {
      expect(isInvoiceOverdue(dueDate: past, status: InvoiceStatus.unpaid), isTrue);
      expect(isInvoiceOverdue(dueDate: past, status: InvoiceStatus.overdue), isTrue);
    });

    test("today is NOT overdue", () {
      expect(isInvoiceOverdue(dueDate: today, status: InvoiceStatus.unpaid), isFalse);
    });

    test('due_date >= today not overdue', () {
      expect(isInvoiceOverdue(dueDate: future, status: InvoiceStatus.unpaid), isFalse);
    });

    test('paid never overdue', () {
      expect(isInvoiceOverdue(dueDate: past, status: InvoiceStatus.paid), isFalse);
    });

    test('null due date not overdue', () {
      expect(isInvoiceOverdue(dueDate: null, status: InvoiceStatus.unpaid), isFalse);
    });

    test('date-only comparison ignores time-of-day', () {
      // due "today" at any time is not overdue.
      final todayLate = DateTime(today.year, today.month, today.day, 23, 59);
      expect(isInvoiceOverdue(dueDate: todayLate, status: InvoiceStatus.unpaid), isFalse);
    });
  });

  group('sortedPayableInvoices', () {
    test('paid + zero-outstanding invoices completely excluded', () {
      final result = PaymentController.sortedPayableInvoices(<InvoiceListItem>[
        item(id: 1, number: 'PAID', status: InvoiceStatus.paid, remaining: 0),
        item(id: 2, number: 'ZERO', status: InvoiceStatus.unpaid, remaining: 0),
        item(id: 3, number: 'OPEN', status: InvoiceStatus.unpaid, remaining: 10),
      ]);
      expect(result.map((i) => i.invoiceNumber), <String>['OPEN']);
    });

    test('overdue first, then not-overdue; earliest due first in each group', () {
      final result = PaymentController.sortedPayableInvoices(<InvoiceListItem>[
        // not overdue
        item(id: 1, number: 'INV-003', dueDate: DateTime(2999, 12, 30)),
        item(id: 2, number: 'INV-004', dueDate: DateTime(2999, 12, 5)),
        // overdue (both < today)
        item(id: 3, number: 'INV-002', dueDate: DateTime(2000, 11, 25), status: InvoiceStatus.overdue),
        item(id: 4, number: 'INV-001', dueDate: DateTime(2000, 11, 20), status: InvoiceStatus.overdue),
        // paid excluded
        item(id: 5, number: 'PAID', status: InvoiceStatus.paid, remaining: 0, dueDate: DateTime(2000, 1, 1)),
      ]);
      expect(result.map((i) => i.invoiceNumber), <String>[
        'INV-001', // overdue, earliest
        'INV-002', // overdue, later
        'INV-004', // not overdue, earliest
        'INV-003', // not overdue, later
      ]);
    });

    test("today's due date is not overdue -> not-overdue group", () {
      final result = PaymentController.sortedPayableInvoices(<InvoiceListItem>[
        item(id: 1, number: 'OVERDUE', dueDate: DateTime(2000, 1, 1), status: InvoiceStatus.overdue),
        item(id: 2, number: 'TODAY', dueDate: today, status: InvoiceStatus.unpaid),
      ]);
      expect(result.map((i) => i.invoiceNumber), <String>['OVERDUE', 'TODAY']);
      // TODAY in not-overdue group; with an overdue first it comes second.
    });

    test('today-only + future are not overdue, earliest first', () {
      final result = PaymentController.sortedPayableInvoices(<InvoiceListItem>[
        item(id: 1, number: 'FUTURE', dueDate: future),
        item(id: 2, number: 'TODAY', dueDate: today),
      ]);
      expect(result.map((i) => i.invoiceNumber), <String>['TODAY', 'FUTURE']);
    });

    test('null due date sorts last within its group', () {
      final result = PaymentController.sortedPayableInvoices(<InvoiceListItem>[
        item(id: 1, number: 'NODUE', dueDate: null),
        item(id: 2, number: 'DUE', dueDate: future),
      ]);
      expect(result.map((i) => i.invoiceNumber), <String>['DUE', 'NODUE']);
    });

    test('does not mutate input', () {
      final input = <InvoiceListItem>[
        item(id: 1, number: 'B', dueDate: DateTime(2999, 2, 1)),
        item(id: 2, number: 'A', dueDate: DateTime(2999, 1, 1)),
      ];
      PaymentController.sortedPayableInvoices(input);
      expect(input.map((i) => i.invoiceNumber), <String>['B', 'A']);
    });
  });

  group('API and cached identical ordering', () {
    test('same input set -> same ordering regardless of source', () {
      final raw = <InvoiceListItem>[
        item(id: 1, number: 'X', dueDate: DateTime(2999, 12, 9)),
        item(id: 2, number: 'Y', dueDate: DateTime(2000, 1, 1), status: InvoiceStatus.overdue),
        item(id: 3, number: 'PAID', status: InvoiceStatus.paid, remaining: 0),
        item(id: 4, number: 'Z', dueDate: DateTime(2999, 11, 1)),
      ];
      // API path and cached path both call sortedPayableInvoices on raw items.
      final apiOrder = PaymentController.sortedPayableInvoices(List.of(raw)).map((i) => i.invoiceNumber).toList();
      final cachedOrder = PaymentController.sortedPayableInvoices(List.of(raw.reversed)).map((i) => i.invoiceNumber).toList();
      expect(apiOrder, cachedOrder);
    });
  });
}
