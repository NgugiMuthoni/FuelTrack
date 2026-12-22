enum PaymentMethod {
  mpesa('mpesa', 'M-Pesa'),
  cash('cash', 'Cash'),
  bankCard('bank_card', 'Bank card');

  const PaymentMethod(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static PaymentMethod fromStorage(String value) {
    return PaymentMethod.values.firstWhere(
      (method) => method.storageValue == value,
      orElse: () => throw FormatException('Unknown payment method: $value'),
    );
  }
}
