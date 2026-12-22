import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';

import '../../core/services/device_file_saver.dart';
import '../../data/models/fuel_sale.dart';
import '../fueltrack_provider.dart';

/// Lists captured dispenser photos and marks missing or expired files unavailable.
class PhotoArchiveScreen extends StatelessWidget {
  const PhotoArchiveScreen({super.key});

  Future<void> _downloadPhoto(BuildContext context, FuelSale sale) async {
    final photoPath = sale.photoPath;
    if (photoPath == null) return;

    try {
      final extension = path.extension(photoPath).toLowerCase();
      final mimeType = switch (extension) {
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        '.heic' => 'image/heic',
        _ => 'image/jpeg',
      };
      await DeviceFileSaver().save(
        bytes: await File(photoPath).readAsBytes(),
        fileName: 'FuelTrack_${path.basename(photoPath)}',
        mimeType: mimeType,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo saved to Pictures/FuelTrack')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save photo: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FuelTrackProvider>();
    final withPhotos = provider.sales
        .where((sale) => sale.photoPath != null)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Photo archive')),
      body: withPhotos.isEmpty
          ? const Center(child: Text('No photographs recorded'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: withPhotos.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final sale = withPhotos[index];
                final captured = sale.photoCapturedAt ?? sale.createdAt;
                final available =
                    sale.photoAvailable &&
                    sale.photoPath != null &&
                    File(sale.photoPath!).existsSync();

                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: available
                        ? FileImage(File(sale.photoPath!))
                        : null,
                    child: available ? null : const Icon(Icons.photo_outlined),
                  ),
                  title: Text(DateFormat('d MMM yyyy, HH:mm').format(captured)),
                  subtitle: Text(
                    '${sale.fuelTypeName ?? 'Fuel'} • ${(sale.litresMilli / 1000).toStringAsFixed(3)} litres • KES ${(sale.amountCents / 100).toStringAsFixed(2)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(available ? 'Available' : 'Unavailable'),
                      if (available)
                        IconButton(
                          tooltip: 'Download photo',
                          onPressed: () => _downloadPhoto(context, sale),
                          icon: const Icon(Icons.download),
                        ),
                    ],
                  ),
                  onTap: available
                      ? () => showDialog<void>(
                          context: context,
                          builder: (_) => Dialog(
                            child: InteractiveViewer(
                              child: Image.file(
                                File(sale.photoPath!),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        )
                      : null,
                );
              },
            ),
    );
  }
}
