import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/core/services/sales_report_pdf.dart';
import 'package:fueltrack/data/models/fuel_sale.dart';
import 'package:fueltrack/data/models/payment_method.dart';

void main() {
  test('builds a PDF report for the selected period', () async {
    final bytes = await SalesReportPdf().build(
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 22),
      sales: [
        FuelSale(
          id: 'report-sale',
          fuelTypeId: 1,
          fuelTypeName: 'Petrol',
          litresMilli: 12500,
          amountCents: 250000,
          paymentMethod: PaymentMethod.bankCard,
          createdAt: DateTime.utc(2026, 12, 15, 9, 30),
        ),
      ],
    );

    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
}
