import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/models/fuel_sale.dart';

class SalesReportPdf {
  Future<List<int>> build({
    required DateTime start,
    required DateTime end,
    required List<FuelSale> sales,
  }) async {
    final orderedSales = [...sales]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final amountFormat = NumberFormat('#,##0.00', 'en');
    final litresTotal = orderedSales.fold<int>(
      0,
      (total, sale) => total + sale.litresMilli,
    );
    final amountTotal = orderedSales.fold<int>(
      0,
      (total, sale) => total + sale.amountCents,
    );
    final document = pw.Document();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'Fuel sales of the period',
            style: const pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${DateFormat('dd MMM yyyy').format(start)} - '
            '${DateFormat('dd MMM yyyy').format(end)}',
          ),
          pw.SizedBox(height: 16),
          if (orderedSales.isEmpty)
            pw.Text('No sales were recorded during this period.')
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'Date and time',
                'Fuel sold',
                'Amount paid',
                'Payment',
              ],
              data: [
                for (final sale in orderedSales)
                  [
                    dateFormat.format(sale.createdAt.toLocal()),
                    '${sale.fuelTypeName ?? 'Fuel'}\n'
                        '${(sale.litresMilli / 1000).toStringAsFixed(3)} L',
                    'KES ${amountFormat.format(sale.amountCents / 100)}',
                    sale.paymentMethod.label,
                  ],
              ],
              headerStyle: const pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green800,
              ),
              cellPadding: const pw.EdgeInsets.all(6),
              cellAlignment: pw.Alignment.centerLeft,
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(1.7),
                2: pw.FlexColumnWidth(1.7),
                3: pw.FlexColumnWidth(1.2),
              },
            ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Total fuel sold: ${(litresTotal / 1000).toStringAsFixed(3)} L',
          ),
          pw.Text(
            'Total amount paid: KES ${amountFormat.format(amountTotal / 100)}',
          ),
          pw.Text('Transactions: ${orderedSales.length}'),
        ],
      ),
    );

    return document.save();
  }
}
