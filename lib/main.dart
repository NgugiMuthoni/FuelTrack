import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:workmanager/workmanager.dart';

import 'core/services/photo_storage.dart';
import 'data/repositories/fuel_repository.dart';

import 'presentation/app_shell.dart';
import 'presentation/fueltrack_provider.dart';

Future<void> _cleanupExpiredPhotos() async {
  final retention = await FuelRepository().getPhotoRetentionPeriod();
  await PhotoStorage().cleanupExpiredPhotos(retention: retention);
}

// WorkManager entry point. This runs outside the normal widget lifecycle.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    await _cleanupExpiredPhotos();
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean once before the app opens, then register the daily background cleanup.
  await _cleanupExpiredPhotos();
  Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  Workmanager().registerPeriodicTask(
    'fueltrack-photo-cleanup',
    'fueltrackPhotoCleanup',
    frequency: const Duration(hours: 24),
  );
  runApp(const FuelTrackApp());
}

class FuelTrackApp extends StatelessWidget {
  const FuelTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FuelTrackProvider()..initialize(),
      child: MaterialApp(
        title: 'FuelTrack',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B4D)),
          useMaterial3: true,
        ),
        home: const FuelTrackAppShell(),
      ),
    );
  }
}
