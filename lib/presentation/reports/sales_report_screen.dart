import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/services/device_file_saver.dart';
import '../../core/services/sales_report_pdf.dart';
import '../fueltrack_provider.dart';

class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  late DateTimeRange _period;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final start = today.subtract(const Duration(days: 6));
    _period = DateTimeRange(
      start: DateTime(start.year, start.month, start.day),
      end: DateTime(today.year, today.month, today.day),
    );
  }

  Future<void> _selectPeriod() async {
    final today = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: _period,
    );
    if (selected != null && mounted) {
      setState(() => _period = selected);
    }
  }

  Future<void> _generateReport() async {
    setState(() => _isGenerating = true);
    try {
      final sales = await context.read<FuelTrackProvider>().getSalesBetween(
        start: _period.start,
        end: _period.end,
      );
      final bytes = await SalesReportPdf().build(
        start: _period.start,
        end: _period.end,
        sales: sales,
      );
      await DeviceFileSaver().save(
        bytes: Uint8List.fromList(bytes),
        fileName: 'Fuel sales of the period.pdf',
        mimeType: 'application/pdf',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF saved to Downloads/FuelTrack')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not generate report: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('d MMM yyyy');
    return Scaffold(
      appBar: AppBar(title: const Text('Sales report')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Report period'),
            subtitle: Text(
              '${dateFormat.format(_period.start)} - '
              '${dateFormat.format(_period.end)}',
            ),
            trailing: const Icon(Icons.calendar_month),
            onTap: _isGenerating ? null : _selectPeriod,
          ),
          const SizedBox(height: 8),
          const Text(
            'The PDF includes fuel category and litres sold, amount paid, '
            'payment method, and each transaction date and time.',
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isGenerating ? null : _generateReport,
            icon: _isGenerating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf),
            label: Text(
              _isGenerating ? 'Generating...' : 'Generate and save PDF',
            ),
          ),
        ],
      ),
    );
  }
}
