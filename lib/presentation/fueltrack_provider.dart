import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/models/fuel_sale.dart';
import '../data/models/fuel_type.dart';
import '../data/models/photo_retention_period.dart';
import '../core/services/photo_storage.dart';
import '../data/repositories/fuel_repository.dart';

/// Application-wide state: fuel categories, selected-date sales, loading, and errors.
/// Widgets should use this provider instead of querying SQLite directly.
class FuelTrackProvider extends ChangeNotifier {
  FuelTrackProvider({FuelRepository? repository})
    : _repository = repository ?? FuelRepository();

  final FuelRepository _repository;

  List<FuelType> fuelTypes = [];
  List<FuelSale> sales = [];
  PhotoRetentionPeriod photoRetentionPeriod = PhotoRetentionPeriod.oneWeek;
  bool isLoading = false;
  String? errorMessage;

  Future<void> initialize() async {
    await refresh();
  }

  Future<void> refresh({DateTime? date}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      fuelTypes = await _repository.getFuelTypes();
      sales = await _repository.getSales(date: date);
      photoRetentionPeriod = await _repository.getPhotoRetentionPeriod();
    } catch (error) {
      errorMessage = error.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addFuelType(String name) async {
    await _repository.addFuelType(name);
    await refresh();
  }

  Future<void> deactivateFuelType(int id) async {
    await _repository.deactivateFuelType(id);
    await refresh();
  }

  Future<void> createSale(FuelSale sale) async {
    await _repository.createSale(sale);
    await refresh();
  }

  Future<void> updateSale(FuelSale sale) async {
    await _repository.updateSale(sale);
    await refresh();
  }

  Future<void> deleteSale(String id) async {
    await _repository.deleteSale(id);
    await refresh();
  }

  Future<List<FuelSale>> getSalesBetween({
    required DateTime start,
    required DateTime end,
  }) {
    return _repository.getSalesBetween(start: start, end: end);
  }

  Future<void> updatePhotoRetentionPeriod(PhotoRetentionPeriod period) async {
    await _repository.setPhotoRetentionPeriod(period);
    photoRetentionPeriod = period;
    notifyListeners();
    await cleanupPhotos();
  }

  Future<void> cleanupPhotos() async {
    // Refresh first so the provider and archive have current sale metadata.
    await refresh();
    final deletedPaths = await PhotoStorage().cleanupExpiredPhotos(
      retention: photoRetentionPeriod,
    );
    for (final sale in sales) {
      if (!sale.photoAvailable) continue;
      final photoPath = sale.photoPath;
      final isDeleted = photoPath != null && deletedPaths.contains(photoPath);
      final isMissing = photoPath != null && !await File(photoPath).exists();
      if (isDeleted || isMissing) {
        await _repository.markPhotoUnavailable(sale.id);
      }
    }
    await refresh();
  }
}
