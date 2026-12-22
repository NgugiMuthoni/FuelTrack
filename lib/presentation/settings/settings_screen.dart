import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/photo_retention_period.dart';
import '../fueltrack_provider.dart';

/// Manages fuel categories and app-level settings shown to the operator.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _addCategory(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add fuel category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'For example, Kerosene'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (!context.mounted || name == null || name.trim().isEmpty) return;
    try {
      await context.read<FuelTrackProvider>().addFuelType(name);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Fuel category added')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  Future<void> _changePhotoRetention(
    BuildContext context,
    FuelTrackProvider provider,
    PhotoRetentionPeriod? period,
  ) async {
    if (period == null || period == provider.photoRetentionPeriod) return;
    if (period.index < provider.photoRetentionPeriod.index) {
      final confirmed =
          await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Shorten photo retention?'),
              content: Text(
                'Photos older than ${period.label} will be deleted now.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Delete older photos'),
                ),
              ],
            ),
          ) ??
          false;
      if (!confirmed || !context.mounted) return;
    }

    try {
      await provider.updatePhotoRetentionPeriod(period);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Photo retention set to ${period.label}')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FuelTrackProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Fuel categories',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...provider.fuelTypes.map(
            (type) => Card(
              child: ListTile(
                leading: const Icon(Icons.local_gas_station),
                title: Text(type.name),
                trailing: IconButton(
                  tooltip: 'Deactivate ${type.name}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final confirmed =
                        await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Deactivate category?'),
                            content: Text(
                              'Existing sales for ${type.name} will remain available.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, true),
                                child: const Text('Deactivate'),
                              ),
                            ],
                          ),
                        ) ??
                        false;
                    if (confirmed) await provider.deactivateFuelType(type.id);
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _addCategory(context),
            icon: const Icon(Icons.add),
            label: const Text('Add fuel category'),
          ),
          const Divider(height: 32),
          const ListTile(
            leading: Icon(Icons.currency_exchange),
            title: Text('Currency'),
            subtitle: Text('Kenyan Shilling (KES)'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photo retention'),
            subtitle: const Text(
              'Photos older than this are deleted automatically',
            ),
            trailing: DropdownButton<PhotoRetentionPeriod>(
              value: provider.photoRetentionPeriod,
              onChanged: (period) =>
                  _changePhotoRetention(context, provider, period),
              items: PhotoRetentionPeriod.values
                  .map(
                    (period) => DropdownMenuItem(
                      value: period,
                      child: Text(period.label),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
