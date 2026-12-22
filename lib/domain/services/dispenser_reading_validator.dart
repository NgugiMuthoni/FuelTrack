import 'dart:math' as math;

import 'dispenser_ocr_parser.dart';

/// Applies application-level consistency checks to OCR readings.
class DispenserReadingValidator {
  DispenseOcrReading assess(
    DispenseOcrReading reading, {
    required int displayRegionConfidence,
  }) {
    final uncertain = [...reading.uncertainFields];
    var upperConfidence = reading.upperFieldConfidence;
    var lowerConfidence = reading.lowerFieldConfidence;

    if (reading.amountCents == null || reading.amountCents! <= 0) {
      upperConfidence = 0;
      if (!uncertain.contains('Upper cash amount')) {
        uncertain.add('Upper cash amount');
      }
    }
    if (reading.litresMilli == null || reading.litresMilli! <= 0) {
      lowerConfidence = 0;
      if (!uncertain.contains('Lower litres reading')) {
        uncertain.add('Lower litres reading');
      }
    }

    if (reading.unitPriceIsIndependent &&
        reading.amountCents != null &&
        reading.litresMilli != null &&
        reading.unitPriceCents != null) {
      final expectedCents =
          (reading.litresMilli! * reading.unitPriceCents! / 1000).round();
      final difference = (expectedCents - reading.amountCents!).abs();
      final tolerance = math.max(500, (reading.amountCents! * 0.05).round());
      if (difference > tolerance &&
          !uncertain.contains(
            'Amount does not agree with litres and unit price',
          )) {
        uncertain.add('Amount does not agree with litres and unit price');
      }
    }

    final overall =
        ((displayRegionConfidence +
                    upperConfidence +
                    lowerConfidence +
                    reading.formatConfidence) /
                4)
            .round();
    return DispenseOcrReading(
      litresMilli: reading.litresMilli,
      amountCents: reading.amountCents,
      unitPriceCents: reading.unitPriceCents,
      unitPriceIsIndependent: reading.unitPriceIsIndependent,
      confidence: overall,
      uncertainFields: uncertain,
      displayRegionConfidence: displayRegionConfidence,
      upperFieldConfidence: upperConfidence,
      lowerFieldConfidence: lowerConfidence,
      formatConfidence: reading.formatConfidence,
      method: reading.method,
    );
  }
}
