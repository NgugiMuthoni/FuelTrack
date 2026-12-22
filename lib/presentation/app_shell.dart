import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'archive/photo_archive_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'fueltrack_provider.dart';
import 'record_sale/record_sale_screen.dart';
import 'settings/settings_screen.dart';

class FuelTrackAppShell extends StatefulWidget {
  const FuelTrackAppShell({super.key});

  @override
  State<FuelTrackAppShell> createState() => _FuelTrackAppShellState();
}

class _FuelTrackAppShellState extends State<FuelTrackAppShell>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Clean archived photos once the app shell is ready.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FuelTrackProvider>().cleanupPhotos();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<FuelTrackProvider>().cleanupPhotos();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      const DashboardScreen(),
      const RecordSaleScreen(),
      const PhotoArchiveScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 0) context.read<FuelTrackProvider>().refresh();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'Record Sale',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Photos',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
