import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/domain/services/dispenser_ocr_parser.dart';

void main() {
  final parser = DispenserOcrParser();

  test('reads fractional litres and zero currency without losing decimals', () {
    final reading = parser.parseTextLines(['VOLUME 0.72 L', 'TOTAL KES 0.00']);

    expect(reading.litresMilli, 720);
    expect(reading.amountCents, 0);
    expect(reading.uncertainFields, isEmpty);
  });

  test(
    'recognizes comma decimals and grouped KES when labels are separate',
    () {
      final reading = parser.parseTextLines([
        'Litres',
        '0,72',
        'Total amount',
        'KES 1,234.50',
      ]);

      expect(reading.litresMilli, 720);
      expect(reading.amountCents, 123450);
    },
  );

  test('keeps three decimal places for litres and treats grouped currency correctly', () {
    final reading = parser.parseTextLines(['Volume 12.345', 'Cash 1.234']);

    expect(reading.litresMilli, 12345);
    expect(reading.amountCents, 123400);
  });

  test(
    'flags values guessed without matching display labels for confirmation',
    () {
      final reading = parser.parseTextLines(['0.72', '100.00']);

      expect(reading.litresMilli, 720);
      expect(reading.amountCents, 10000);
      expect(reading.uncertainFields, contains('Confirm litres'));
      expect(reading.uncertainFields, contains('Confirm total amount'));
    },
  );

  test(
    'flags disagreement between independently recognized display values',
    () {
      final reading = parser.parseTextLines([
        'Volume 10.00',
        'Unit price 100.00',
        'Total KES 1,500.00',
      ]);

      expect(
        reading.uncertainFields,
        contains('Litres, unit price and total do not agree'),
      );
    },
  );

  test('position parser maps upper row to cash and lower row to litres', () {
    final reading = parser.parsePositionedLines(const [
      PositionedOcrLine(
        text: '25.500',
        bounds: Rect.fromLTRB(20, 240, 170, 280),
      ),
      PositionedOcrLine(
        text: 'KSh 4,500.00',
        bounds: Rect.fromLTRB(20, 100, 200, 140),
      ),
    ], imageHeight: 400);

    expect(reading.amountCents, 450000);
    expect(reading.litresMilli, 25500);
    expect(reading.method, 'position');
    expect(reading.upperFieldConfidence, greaterThan(0));
    expect(reading.lowerFieldConfidence, greaterThan(0));
  });

  test('full-screen fallback uses vertical position for unlabelled rows', () {
    final reading = parser.parseFullScreenLines(const [
      PositionedOcrLine(
        text: '25.500',
        bounds: Rect.fromLTRB(20, 240, 170, 280),
      ),
      PositionedOcrLine(
        text: 'KSh 4,500.00',
        bounds: Rect.fromLTRB(20, 100, 200, 140),
      ),
    ]);

    expect(reading.amountCents, 450000);
    expect(reading.litresMilli, 25500);
    expect(reading.method, 'fallback-position');
  });

  test('derives unit price in cents per litre from integer-backed values', () {
    final reading = parser.parseTextLines([
      'VOLUME 25.500',
      'TOTAL KES 4,500.00',
    ]);

    expect(reading.unitPriceCents, 17647);
    expect(reading.unitPriceIsIndependent, isFalse);
  });
}
