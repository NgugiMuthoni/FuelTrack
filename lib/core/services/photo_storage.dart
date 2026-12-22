import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../data/models/photo_retention_period.dart';

/// Copies captured photos into private app storage and removes expired archives.
class PhotoStorage {
  Future<String> archivePhoto(String sourcePath, DateTime capturedAt) async {
    final directory = await getApplicationDocumentsDirectory();
    final archiveDirectory = Directory(
      path.join(
        directory.path,
        'photos',
        capturedAt.year.toString(),
        capturedAt.month.toString().padLeft(2, '0'),
      ),
    );

    await archiveDirectory.create(recursive: true);
    final fileName =
        '${capturedAt.microsecondsSinceEpoch}_${path.basename(sourcePath)}';
    final destination = path.join(archiveDirectory.path, fileName);
    await File(sourcePath).copy(destination);
    return destination;
  }

  Future<List<String>> cleanupExpiredPhotos({
    PhotoRetentionPeriod retention = PhotoRetentionPeriod.oneWeek,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final photoDirectory = Directory(path.join(directory.path, 'photos'));
    if (!await photoDirectory.exists()) return const [];

    final deletedPaths = <String>[];
    final cutoff = retention.cutoffFrom(DateTime.now());
    await for (final entity in photoDirectory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      try {
        final modified = await entity.lastModified();
        if (modified.isBefore(cutoff)) {
          await entity.delete();
          deletedPaths.add(entity.path);
        }
      } catch (_) {
        // Missing or locked files are left for the next cleanup attempt.
      }
    }
    return deletedPaths;
  }
}
