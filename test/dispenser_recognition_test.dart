import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:fueltrack/domain/services/dispenser_display_detector.dart';
import 'package:fueltrack/domain/services/dispenser_ocr_parser.dart';
import 'package:fueltrack/domain/services/dispenser_reading_validator.dart';

void main() {
  test('detects an expanded crop around vertically arranged numeric rows', () {
    final region = DispenserDisplayDetector().detect(
      const [
        PositionedOcrLine(
          text: '4,500.00',
          bounds: Rect.fromLTRB(100, 180, 260, 222),
        ),
        PositionedOcrLine(
          text: '25.500',
          bounds: Rect.fromLTRB(105, 360, 245, 402),
        ),
      ],
      imageWidth: 800,
      imageHeight: 1000,
    );

    expect(region, isNotNull);
    expect(region!.confidence, greaterThan(0));
    expect(region.normalizedBounds.top, lessThan(0.18));
    expect(region.normalizedBounds.bottom, greaterThan(0.38));
  });

  test('does not require unit price to validate positive readings', () {
    const reading = DispenseOcrReading(
      litresMilli: 25500,
      amountCents: 450000,
      confidence: 90,
    );

    final assessed = DispenserReadingValidator().assess(
      reading,
      displayRegionConfidence: 85,
    );

    expect(assessed.amountCents, 450000);
    expect(assessed.litresMilli, 25500);
    expect(
      assessed.uncertainFields,
      isNot(contains('Amount does not agree with litres and unit price')),
    );
  });

  test('flags disagreement when unit price is independently recognized', () {
    const reading = DispenseOcrReading(
      litresMilli: 25500,
      amountCents: 600000,
      unitPriceCents: 17000,
      unitPriceIsIndependent: true,
      confidence: 90,
    );

    final assessed = DispenserReadingValidator().assess(
      reading,
      displayRegionConfidence: 85,
    );

    expect(
      assessed.uncertainFields,
      contains('Amount does not agree with litres and unit price'),
    );
  });
}
