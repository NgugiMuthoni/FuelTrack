import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/fuel_sale.dart';
import '../models/fuel_type.dart';
import '../models/photo_retention_period.dart';

/// Converts domain operations into SQLite queries and keeps database code out of widgets.
class FuelRepository {
  Future<Database> get _database => AppDatabase.instance.database;

  Future<List<FuelType>> getFuelTypes({bool activeOnly = true}) async {
    final db = await _database;
    final rows = await db.query(
      'fuel_types',
      where: activeOnly ? 'is_active = ?' : null,
      whereArgs: activeOnly ? const [1] : null,
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(FuelType.fromMap).toList();
  }

  Future<FuelType> addFuelType(String rawName) async {
    final name = rawName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) throw ArgumentError('Fuel category name is required');
    if (name.length > 40) throw ArgumentError('Use 40 characters or fewer');

    final db = await _database;
    final existing = await db.query(
      'fuel_types',
      where: 'LOWER(name) = ? COLLATE NOCASE',
      whereArgs: [name.toLowerCase()],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('A fuel category with this name already exists');
    }

    final id = await db.insert('fuel_types', {
      'name': name,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'is_active': 1,
    });
    final row = await db.query('fuel_types', where: 'id = ?', whereArgs: [id]);
    return FuelType.fromMap(row.single);
  }

  Future<void> deactivateFuelType(int id) async {
    final db = await _database;
    // Categories with history are retained as inactive; unused categories are removed.
    await db.transaction((txn) async {
      final salesCount =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM fuel_sales WHERE fuel_type_id = ?',
              [id],
            ),
          ) ??
          0;
      if (salesCount > 0) {
        await txn.update(
          'fuel_types',
          {'is_active': 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      } else {
        await txn.delete('fuel_types', where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  Future<void> createSale(FuelSale sale) async {
    if (sale.litresMilli < 0) throw ArgumentError('Litres cannot be negative');
    if (sale.amountCents < 0) throw ArgumentError('Amount cannot be negative');

    final db = await _database;
    await db.insert(
      'fuel_sales',
      sale.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<void> updateSale(FuelSale sale) async {
    if (sale.litresMilli < 0) throw ArgumentError('Litres cannot be negative');
    if (sale.amountCents < 0) throw ArgumentError('Amount cannot be negative');

    final db = await _database;
    await db.update(
      'fuel_sales',
      sale.toMap(),
      where: 'id = ?',
      whereArgs: [sale.id],
    );
  }

  Future<void> deleteSale(String id) async {
    final db = await _database;
    await db.delete('fuel_sales', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<FuelSale>> getSales({DateTime? date}) async {
    final db = await _database;
    String? where;
    List<Object?>? whereArgs;

    if (date != null) {
      final start = DateTime(date.year, date.month, date.day).toUtc();
      final end = start.add(const Duration(days: 1));
      where = 'fuel_sales.created_at >= ? AND fuel_sales.created_at < ?';
      whereArgs = [start.toIso8601String(), end.toIso8601String()];
    }

    final rows = await db.rawQuery('''
      SELECT fuel_sales.*, fuel_types.name AS fuel_type_name
      FROM fuel_sales
      INNER JOIN fuel_types ON fuel_types.id = fuel_sales.fuel_type_id
      ${where == null ? '' : 'WHERE $where'}
      ORDER BY fuel_sales.created_at DESC
    ''', whereArgs);

    return rows.map(FuelSale.fromMap).toList();
  }

  Future<List<FuelSale>> getSalesBetween({
    required DateTime start,
    required DateTime end,
  }) async {
    if (end.isBefore(start)) {
      throw ArgumentError('The report end date must not be before its start');
    }

    final db = await _database;
    final startInclusive = DateTime(start.year, start.month, start.day).toUtc();
    final endExclusive = DateTime(end.year, end.month, end.day + 1).toUtc();
    final rows = await db.rawQuery(
      '''
      SELECT fuel_sales.*, fuel_types.name AS fuel_type_name
      FROM fuel_sales
      INNER JOIN fuel_types ON fuel_types.id = fuel_sales.fuel_type_id
      WHERE fuel_sales.created_at >= ? AND fuel_sales.created_at < ?
      ORDER BY fuel_sales.created_at DESC
    ''',
      [startInclusive.toIso8601String(), endExclusive.toIso8601String()],
    );
    return rows.map(FuelSale.fromMap).toList();
  }

  Future<PhotoRetentionPeriod> getPhotoRetentionPeriod() async {
    final db = await _database;
    final rows = await db.query(
      'app_settings',
      columns: ['setting_value'],
      where: 'setting_key = ?',
      whereArgs: const ['photo_retention_period'],
      limit: 1,
    );
    if (rows.isEmpty) return PhotoRetentionPeriod.oneWeek;
    return PhotoRetentionPeriod.fromStorage(
      rows.single['setting_value'] as String,
    );
  }

  Future<void> setPhotoRetentionPeriod(PhotoRetentionPeriod period) async {
    final db = await _database;
    await db.insert('app_settings', {
      'setting_key': 'photo_retention_period',
      'setting_value': period.name,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> markPhotoUnavailable(String saleId) async {
    final db = await _database;
    return db.update(
      'fuel_sales',
      {
        'photo_available': 0,
        'photo_deleted_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [saleId],
    );
  }
}
