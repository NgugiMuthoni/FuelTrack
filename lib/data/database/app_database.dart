import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Owns the singleton SQLite connection and FuelTrack's versioned schema.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    final directory = await getApplicationDocumentsDirectory();
    final databasePath = path.join(directory.path, 'fueltrack.db');

    // Foreign keys preserve valid fuel-category relationships for every sale.
    return openDatabase(
      databasePath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE fuel_types (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE,
        created_at TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        UNIQUE(name)
      )
    ''');

    await db.execute('''
      CREATE TABLE fuel_sales (
        id TEXT PRIMARY KEY,
        fuel_type_id INTEGER NOT NULL,
        litres_milli INTEGER NOT NULL CHECK (litres_milli >= 0),
        amount_cents INTEGER NOT NULL CHECK (amount_cents >= 0),
        unit_price INTEGER,
        created_at TEXT NOT NULL,
        photo_path TEXT,
        photo_available INTEGER NOT NULL DEFAULT 1,
        photo_captured_at TEXT,
        photo_deleted_at TEXT,
        FOREIGN KEY (fuel_type_id) REFERENCES fuel_types(id)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_fuel_sales_created_at ON fuel_sales(created_at)',
    );
    await db.execute(
      'CREATE INDEX idx_fuel_sales_fuel_type_id ON fuel_sales(fuel_type_id)',
    );

    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('fuel_types', {
      'name': 'Petrol',
      'created_at': now,
      'is_active': 1,
    });
    await db.insert('fuel_types', {
      'name': 'Diesel',
      'created_at': now,
      'is_active': 1,
    });
  }

  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Versioned migrations are added here before future schema changes.
  }
}
