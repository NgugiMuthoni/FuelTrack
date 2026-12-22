import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/data/models/fuel_sale.dart';

void main() {
  test('FuelSale preserves milli-litres and cents as integers', () {
    final sale = FuelSale(
      id: 'test-sale',
      fuelTypeId: 1,
      litresMilli: 24650,
      amountCents: 345678,
      unitPrice: 14020,
      createdAt: DateTime.utc(2026, 12, 15),
    );

    final restored = FuelSale.fromMap(sale.toMap());

    expect(restored.litresMilli, 24650);
    expect(restored.amountCents, 345678);
    expect(restored.unitPrice, 14020);
  });

  test('FuelSale round-trips optional unavailable photo metadata', () {
    final sale = FuelSale(
      id: 'test-photo',
      fuelTypeId: 2,
      litresMilli: 1000,
      amountCents: 10000,
      createdAt: DateTime.utc(2026, 12, 15),
      photoAvailable: false,
      photoDeletedAt: DateTime.utc(2026, 12, 16),
    );

    final restored = FuelSale.fromMap(sale.toMap());

    expect(restored.photoAvailable, false);
    expect(restored.photoDeletedAt, isNotNull);
  });
}
