import 'payment_method.dart';

/// A recorded fuel transaction.
/// Litres and currency stay in integer units: milli-litres and currency cents.
class FuelSale {
  const FuelSale({
    required this.id,
    required this.fuelTypeId,
    required this.litresMilli,
    required this.amountCents,
    required this.createdAt,
    this.paymentMethod = PaymentMethod.cash,
    this.fuelTypeName,
    this.unitPrice,
    this.photoPath,
    this.photoAvailable = true,
    this.photoCapturedAt,
    this.photoDeletedAt,
  });

  final String id;
  final int fuelTypeId;
  final String? fuelTypeName;
  final int litresMilli;
  final int amountCents;
  final PaymentMethod paymentMethod;
  final int? unitPrice;
  final DateTime createdAt;
  final String? photoPath;
  final bool photoAvailable;
  final DateTime? photoCapturedAt;
  final DateTime? photoDeletedAt;

  factory FuelSale.fromMap(Map<String, Object?> map) {
    return FuelSale(
      id: map['id'] as String,
      fuelTypeId: map['fuel_type_id'] as int,
      fuelTypeName: map['fuel_type_name'] as String?,
      litresMilli: map['litres_milli'] as int,
      amountCents: map['amount_cents'] as int,
      paymentMethod: PaymentMethod.fromStorage(
        map['payment_method'] as String? ?? PaymentMethod.cash.storageValue,
      ),
      unitPrice: map['unit_price'] as int?,
      createdAt: DateTime.parse(map['created_at'] as String),
      photoPath: map['photo_path'] as String?,
      photoAvailable: (map['photo_available'] as int? ?? 1) == 1,
      photoCapturedAt: map['photo_captured_at'] == null
          ? null
          : DateTime.parse(map['photo_captured_at'] as String),
      photoDeletedAt: map['photo_deleted_at'] == null
          ? null
          : DateTime.parse(map['photo_deleted_at'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'fuel_type_id': fuelTypeId,
      'litres_milli': litresMilli,
      'amount_cents': amountCents,
      'payment_method': paymentMethod.storageValue,
      'unit_price': unitPrice,
      'created_at': createdAt.toUtc().toIso8601String(),
      'photo_path': photoPath,
      'photo_available': photoAvailable ? 1 : 0,
      'photo_captured_at': photoCapturedAt?.toUtc().toIso8601String(),
      'photo_deleted_at': photoDeletedAt?.toUtc().toIso8601String(),
    };
  }
}
