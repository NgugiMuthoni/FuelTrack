import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../fueltrack_provider.dart';
import '../reports/sales_report_screen.dart';

/// Displays one day's totals and a fuel-category breakdown.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime _selectedDate = DateTime.now();

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      if (mounted) {
        await context.read<FuelTrackProvider>().refresh(date: picked);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FuelTrackProvider>();
    final sales = provider.sales;

    final litres = sales.fold<int>(0, (sum, sale) => sum + sale.litresMilli);
    final amount = sales.fold<int>(0, (sum, sale) => sum + sale.amountCents);
    final currency = NumberFormat.currency(
      locale: 'en_KE',
      symbol: 'KES ',
      decimalDigits: 2,
    );

    final Map<String, _CategoryTotals> totals = {};
    for (final sale in sales) {
      final name = sale.fuelTypeName ?? 'Unknown';
      final current = totals[name] ?? _CategoryTotals();
      current.litresMilli += sale.litresMilli;
      current.amountCents += sale.amountCents;
      current.count++;
      totals[name] = current;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily sales'),
        actions: [
          IconButton(
            tooltip: 'Generate sales report',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SalesReportScreen(),
              ),
            ),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
          IconButton(
            tooltip: 'Select date',
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.refresh(date: _selectedDate),
        child: provider.isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    DateFormat('EEEE, d MMMM yyyy').format(_selectedDate),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _Metric(
                              label: 'Collected',
                              value: currency.format(amount / 100),
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: 'Litres',
                              value: (litres / 1000).toStringAsFixed(3),
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: 'Sales',
                              value: '${sales.length}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'By fuel category',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (totals.isEmpty)
                    const Card(
                      child: ListTile(
                        title: Text('No sales recorded for this date'),
                      ),
                    )
                  else
                    ...totals.entries.map((entry) {
                      final value = entry.value;
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.local_gas_station),
                          ),
                          title: Text(entry.key),
                          subtitle: Text(
                            '${(value.litresMilli / 1000).toStringAsFixed(3)} litres • ${value.count} transactions',
                          ),
                          trailing: Text(
                            currency.format(value.amountCents / 100),
                          ),
                        ),
                      );
                    }),
                  if (provider.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        provider.errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _CategoryTotals {
  int litresMilli = 0;
  int amountCents = 0;
  int count = 0;
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
