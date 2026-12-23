import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/app/theme/app_theme.dart';
import 'package:test/core/utils/app_enum.dart';
import 'package:test/core/widgets/app_font_size_scope.dart';
import 'package:test/features/payments/domain/entities/payment_dashboard.dart';
import 'package:test/features/payments/presentation/widgets/invoice_card.dart';

RecentInvoice buildInvoice({
  String number = 'INV/2026/00010',
  String category = 'Monthly Fees',
  bool overdue = true,
  bool hasPendingPayment = true,
  InvoiceStatus status = InvoiceStatus.unpaid,
}) {
  return RecentInvoice(
    id: 1,
    invoiceNumber: number,
    billingPeriod: '2026-12',
    totalAmount: 12345,
    status: status,
    invoiceDate: DateTime(2026, 12, 1),
    dueDate: overdue ? DateTime(2020, 1, 10) : DateTime(2030, 1, 10),
    hasPendingPayment: hasPendingPayment,
    pendingPaymentReference: 'PAY-1',
    invoiceLabel: category,
  );
}

Future<void> pumpInvoiceCard(
  WidgetTester tester, {
  required RecentInvoice invoice,
  double fontSize = 15,
  double deviceScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844))
              .copyWith(textScaler: TextScaler.linear(deviceScale)),
          child: AppFontSizeScope(
            fontSize: fontSize,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: InvoiceCard(invoice: invoice, currency: 'USD'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final fontSize in <double>[12, 15, 18, 20, 24]) {
    for (final deviceScale in <double>[1.0, 2.0]) {
      testWidgets(
        'invoice card does not overflow at ${fontSize}sp with device scale '
        '$deviceScale',
        (tester) async {
          await pumpInvoiceCard(
            tester,
            invoice: buildInvoice(),
            fontSize: fontSize,
            deviceScale: deviceScale,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('long invoice number is fully present and readable', (
    tester,
  ) async {
    const number = 'INV/2026/00010';
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(number: number),
      fontSize: 20,
      deviceScale: 2.0,
    );

    expect(find.text(number), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short invoice number renders', (tester) async {
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(number: 'INV-1'),
      fontSize: 20,
      deviceScale: 1.0,
    );

    expect(find.text('INV-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long category label stays inside the card at 20sp', (
    tester,
  ) async {
    const category = 'Monthly Fees and Common Area Maintenance Charges';
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(category: category),
      fontSize: 20,
      deviceScale: 2.0,
    );

    final card = tester.getRect(find.byType(InvoiceCard));
    final label = tester.getRect(find.text(category));

    expect(card.contains(label.topLeft), isTrue);
    expect(card.contains(label.bottomRight), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('amount stays visible and overdue sits below it at 20sp', (
    tester,
  ) async {
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(),
      fontSize: 20,
      deviceScale: 1.0,
    );

    expect(find.text('\$12,345.00'), findsOneWidget);
    expect(find.textContaining('Over Due'), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('Over Due')).dy,
      greaterThan(tester.getTopLeft(find.text('\$12,345.00')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('card stays inside the screen width', (tester) async {
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(),
      fontSize: 20,
      deviceScale: 2.0,
    );

    final card = tester.getRect(find.byType(InvoiceCard));
    expect(card.left, greaterThanOrEqualTo(0));
    expect(card.right, lessThanOrEqualTo(390));
  });

  testWidgets('paid invoice renders without the overdue label', (tester) async {
    await pumpInvoiceCard(
      tester,
      invoice: buildInvoice(
        status: InvoiceStatus.paid,
        overdue: false,
        hasPendingPayment: false,
      ),
      fontSize: 20,
      deviceScale: 1.0,
    );

    expect(find.textContaining('Over Due'), findsNothing);
    expect(find.text('In Progress'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
