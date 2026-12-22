import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/ocr_feedback_log.dart';
import '../../../core/services/photo_storage.dart';
import '../../../domain/services/dispenser_ocr_parser.dart';
import '../../data/models/payment_method.dart';
import '../../data/models/fuel_sale.dart';
import '../fueltrack_provider.dart';
import 'capture_dispenser_screen.dart';

/// Handles manual sale entry, OCR capture, sale editing, and sale deletion.
class RecordSaleScreen extends StatefulWidget {
  const RecordSaleScreen({super.key});

  @override
  State<RecordSaleScreen> createState() => _RecordSaleScreenState();
}

class _RecordSaleScreenState extends State<RecordSaleScreen> {
  final _litresController = TextEditingController();
  final _amountController = TextEditingController();
  int? _fuelTypeId;
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  int? _unitPriceCents;
  String? _photoPath;
  DateTime? _photoCapturedAt;
  DispenseOcrReading? _capturedReading;
  bool _needsOcrConfirmation = false;

  @override
  void dispose() {
    _litresController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_fuelTypeId == null) {
      _showMessage('Select a fuel category');
      return;
    }

    final litres = double.tryParse(_litresController.text.trim());
    final amount = double.tryParse(_amountController.text.trim());
    if (litres == null || litres <= 0) {
      _showMessage('Enter valid litres');
      return;
    }
    if (amount == null || amount <= 0) {
      _showMessage('Enter a valid amount');
      return;
    }

    if (_needsOcrConfirmation) {
      final confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Confirm dispenser readings'),
              content: Text(
                'FUEL AMOUNT  KSh ${amount.toStringAsFixed(2)}\n'
                'LITRES SOLD  ${litres.toStringAsFixed(3)} L\n\n'
                '${_photoPath == null ? 'No photo is attached.' : 'The original dispenser photo will be attached.'} '
                'Check both editable values before saving.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Review'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Confirm and save'),
                ),
              ],
            ),
          ) ??
          false;
      if (!confirmed || !mounted) return;
    }

    final litresMilli = (litres * 1000).round();
    final amountCents = (amount * 100).round();
    final unitPriceCents =
        _capturedReading != null && !_capturedReading!.unitPriceIsIndependent
        ? ((amountCents * 1000) / litresMilli).round()
        : _unitPriceCents;

    try {
      await context.read<FuelTrackProvider>().createSale(
        FuelSale(
          id: const Uuid().v4(),
          fuelTypeId: _fuelTypeId!,
          paymentMethod: _paymentMethod,
          litresMilli: litresMilli,
          amountCents: amountCents,
          unitPrice: unitPriceCents,
          createdAt: DateTime.now(),
          photoPath: _photoPath,
          photoAvailable: _photoPath != null,
          photoCapturedAt: _photoCapturedAt,
        ),
      );
      final capturedReading = _capturedReading;
      if (capturedReading != null) {
        try {
          await OcrFeedbackLog().record(
            capturedAt: _photoCapturedAt ?? DateTime.now(),
            method: capturedReading.method,
            confidence: capturedReading.confidence,
            recognizedAmountCents: capturedReading.amountCents,
            recognizedLitresMilli: capturedReading.litresMilli,
            confirmedAmountCents: amountCents,
            confirmedLitresMilli: litresMilli,
          );
        } catch (_) {
          // Recognition feedback is best-effort and does not block a sale.
        }
      }
      if (!mounted) return;
      _litresController.clear();
      _amountController.clear();
      _unitPriceCents = null;
      _paymentMethod = PaymentMethod.cash;
      _photoPath = null;
      _photoCapturedAt = null;
      _capturedReading = null;
      _needsOcrConfirmation = false;
      _showMessage('Sale recorded');
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _captureAndRead() async {
    final captured = await Navigator.push<CapturedDispense>(
      context,
      MaterialPageRoute(builder: (_) => const CaptureDispenserScreen()),
    );
    if (captured == null || !mounted) return;

    final capturedAt = DateTime.now();
    var archivedPath = <String>[];
    try {
      final photoPath = await PhotoStorage().archivePhoto(
        captured.originalPhotoPath,
        capturedAt,
      );
      archivedPath = [photoPath];
    } catch (_) {
      _showMessage('The photo could not be archived; enter values manually');
    }

    setState(() {
      if (captured.reading.litresMilli != null) {
        _litresController.text = (captured.reading.litresMilli! / 1000)
            .toStringAsFixed(3);
      }
      if (captured.reading.amountCents != null) {
        _amountController.text = (captured.reading.amountCents! / 100)
            .toStringAsFixed(2);
      }
      _capturedReading = captured.reading;
      _needsOcrConfirmation = true;
      _unitPriceCents = captured.reading.unitPriceCents;
      _photoPath = archivedPath.isEmpty ? null : archivedPath.first;
      _photoCapturedAt = _photoPath == null ? null : capturedAt;
    });

    if (captured.reading.uncertainFields.isNotEmpty) {
      _showMessage(
        'Check values: ${captured.reading.uncertainFields.join(', ')}',
      );
    } else {
      _showMessage(
        'Recognised with ${captured.reading.confidence}% confidence. Confirm before saving.',
      );
    }
  }

  Future<void> _editSale(
    BuildContext context,
    FuelTrackProvider provider,
    FuelSale sale,
  ) async {
    final litresController = TextEditingController(
      text: (sale.litresMilli / 1000).toStringAsFixed(3),
    );
    final amountController = TextEditingController(
      text: (sale.amountCents / 100).toStringAsFixed(2),
    );
    int fuelTypeId = sale.fuelTypeId;
    var paymentMethod = sale.paymentMethod;

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (dialogContext, setDialogState) => AlertDialog(
              title: const Text('Edit transaction'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: fuelTypeId,
                      items: provider.fuelTypes
                          .map(
                            (type) => DropdownMenuItem(
                              value: type.id,
                              child: Text(type.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => fuelTypeId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<PaymentMethod>(
                      initialValue: paymentMethod,
                      decoration: const InputDecoration(
                        labelText: 'Means of payment',
                      ),
                      items: PaymentMethod.values
                          .map(
                            (method) => DropdownMenuItem(
                              value: method,
                              child: Text(method.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => paymentMethod = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: litresController,
                      decoration: const InputDecoration(labelText: 'Litres'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: amountController,
                      decoration: const InputDecoration(
                        labelText: 'Amount (KES)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
        ) ??
        false;

    if (!confirmed || !context.mounted) return;
    final litres = double.tryParse(litresController.text.trim());
    final amount = double.tryParse(amountController.text.trim());
    if (litres == null || litres <= 0 || amount == null || amount <= 0) {
      _showMessage('Enter valid litres and amount');
      return;
    }

    await provider.updateSale(
      FuelSale(
        id: sale.id,
        fuelTypeId: fuelTypeId,
        paymentMethod: paymentMethod,
        litresMilli: (litres * 1000).round(),
        amountCents: (amount * 100).round(),
        unitPrice: sale.unitPrice,
        createdAt: sale.createdAt,
        photoPath: sale.photoPath,
        photoAvailable: sale.photoAvailable,
        photoCapturedAt: sale.photoCapturedAt,
        photoDeletedAt: sale.photoDeletedAt,
      ),
    );
    litresController.dispose();
    amountController.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FuelTrackProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Record sale')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _captureAndRead,
            icon: const Icon(Icons.photo_camera),
            label: const Text('Capture dispenser'),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<int>(
            initialValue: _fuelTypeId,
            decoration: const InputDecoration(
              labelText: 'Fuel category',
              border: OutlineInputBorder(),
            ),
            items: provider.fuelTypes
                .map(
                  (type) =>
                      DropdownMenuItem(value: type.id, child: Text(type.name)),
                )
                .toList(),
            onChanged: (value) => setState(() => _fuelTypeId = value),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<PaymentMethod>(
            initialValue: _paymentMethod,
            decoration: const InputDecoration(
              labelText: 'Means of payment',
              border: OutlineInputBorder(),
            ),
            items: PaymentMethod.values
                .map(
                  (method) => DropdownMenuItem(
                    value: method,
                    child: Text(method.label),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _paymentMethod = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _litresController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Litres',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Total amount (KES)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Save transaction'),
          ),
          const SizedBox(height: 24),
          Text(
            'Recent transactions',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...provider.sales
              .take(20)
              .map(
                (sale) => Card(
                  child: ListTile(
                    title: Text(sale.fuelTypeName ?? 'Fuel'),
                    subtitle: Text(
                      '${(sale.litresMilli / 1000).toStringAsFixed(3)} litres • ${sale.paymentMethod.label}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'KES ${(sale.amountCents / 100).toStringAsFixed(2)}',
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'delete') {
                              final confirmed =
                                  await showDialog<bool>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('Delete transaction?'),
                                      content: const Text(
                                        'This cannot be undone.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            false,
                                          ),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            true,
                                          ),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  ) ??
                                  false;
                              if (confirmed) await provider.deleteSale(sale.id);
                            } else if (action == 'edit') {
                              await _editSale(context, provider, sale);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
