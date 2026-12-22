import 'dart:math';
import 'dart:ui' show Rect;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// OCR result plus confidence and field-assignment metadata.
class DispenseOcrReading {
  const DispenseOcrReading({
    required this.litresMilli,
    required this.amountCents,
    required this.confidence,
    this.unitPriceCents,
    this.unitPriceIsIndependent = false,
    this.uncertainFields = const [],
    this.displayRegionConfidence = 0,
    this.upperFieldConfidence = 0,
    this.lowerFieldConfidence = 0,
    this.formatConfidence = 0,
    this.method = 'fallback',
  });

  final int? litresMilli;
  final int? amountCents;
  final int? unitPriceCents;
  final bool unitPriceIsIndependent;
  final int confidence;
  final List<String> uncertainFields;
  final int displayRegionConfidence;
  final int upperFieldConfidence;
  final int lowerFieldConfidence;
  final int formatConfidence;
  final String method;

  bool get isHighConfidence =>
      litresMilli != null && amountCents != null && confidence >= 75;
}

class PositionedOcrLine {
  const PositionedOcrLine({required this.text, required this.bounds});

  final String text;
  final Rect bounds;
}

class DispenserOcrParser {
  /// Parses a complete ML Kit result using labels first and row position as fallback.
  DispenseOcrReading parse(RecognizedText text) {
    final lines = text.blocks
        .expand((block) => block.lines)
        .map((line) => _OcrLine(line.text.trim(), line.boundingBox))
        .where((line) => line.text.isNotEmpty)
        .toList();
    return _parseFullScreenLines(lines);
  }

  DispenseOcrReading parseTextLines(List<String> lines) {
    return _parseLines([
      for (var index = 0; index < lines.length; index++)
        _OcrLine(lines[index].trim(), Rect.fromLTWH(0, index * 32, 200, 20)),
    ]);
  }

  DispenseOcrReading parseFullScreenLines(List<PositionedOcrLine> lines) {
    return _parseFullScreenLines([
      for (final line in lines) _OcrLine(line.text.trim(), line.bounds),
    ]);
  }

  DispenseOcrReading _parseFullScreenLines(List<_OcrLine> lines) {
    final labelled = _parseLines(lines);
    final needsPositionFallback =
        labelled.litresMilli == null ||
        labelled.amountCents == null ||
        labelled.uncertainFields.contains('Confirm litres') ||
        labelled.uncertainFields.contains('Confirm total amount');
    if (!needsPositionFallback) return labelled;

    final positioned = parsePositionedLines([
      for (final line in lines)
        PositionedOcrLine(text: line.text, bounds: line.bounds),
    ], method: 'fallback-position');
    if (positioned.litresMilli == null || positioned.amountCents == null) {
      return labelled;
    }
    return positioned;
  }

  DispenseOcrReading parsePositionedLines(
    List<PositionedOcrLine> lines, {
    int? imageHeight,
    String method = 'position',
  }) {
    // Dispenser rows are positional: upper line is cash, lower line is litres.
    final numericLines =
        lines.where((line) => RegExp(r'\d').hasMatch(line.text)).toList()
          ..sort((a, b) => a.bounds.center.dy.compareTo(b.bounds.center.dy));

    if (numericLines.length < 2) {
      return DispenseOcrReading(
        litresMilli: null,
        amountCents: null,
        confidence: 0,
        uncertainFields: ['Could not identify both display rows'],
        method: method,
      );
    }

    final upper = numericLines.first;
    final lower = numericLines.last;
    final separation = lower.bounds.center.dy - upper.bounds.center.dy;
    final minSeparation = imageHeight == null ? 8.0 : imageHeight * 0.04;
    if (separation < minSeparation) {
      return DispenseOcrReading(
        litresMilli: null,
        amountCents: null,
        confidence: 0,
        uncertainFields: ['Display rows are not vertically separated'],
        method: method,
      );
    }

    final upperNumber = _singleNumericValue(upper.text, monetary: true);
    final lowerNumber = _singleNumericValue(lower.text);
    final amountCents = upperNumber == null
        ? null
        : (upperNumber * 100).round();
    final litresMilli = lowerNumber == null
        ? null
        : (lowerNumber * 1000).round();
    final displayRegionConfidence = numericLines.length == 2 ? 85 : 65;
    final upperConfidence = _fieldConfidence(upper.text, upperNumber);
    final lowerConfidence = _fieldConfidence(lower.text, lowerNumber);
    final formatConfidence = _formatConfidence(upper.text, lower.text);
    final uncertain = <String>[];
    if (amountCents == null) uncertain.add('Upper cash amount');
    if (litresMilli == null) uncertain.add('Lower litres reading');
    if (upperConfidence < 60) uncertain.add('Confirm cash amount');
    if (lowerConfidence < 60) uncertain.add('Confirm litres');

    final overall =
        ((displayRegionConfidence +
                    upperConfidence +
                    lowerConfidence +
                    formatConfidence) /
                4)
            .round();
    return DispenseOcrReading(
      litresMilli: litresMilli,
      amountCents: amountCents,
      confidence: overall,
      uncertainFields: uncertain,
      displayRegionConfidence: displayRegionConfidence,
      upperFieldConfidence: upperConfidence,
      lowerFieldConfidence: lowerConfidence,
      formatConfidence: formatConfidence,
      method: method,
    );
  }

  double? _singleNumericValue(String text, {bool monetary = false}) {
    final matches = RegExp(r'[0-9]+(?:[.,][0-9]+)*').allMatches(text).toList();
    if (matches.length != 1) return null;
    return _parseNumber(matches.single.group(0)!, monetary: monetary);
  }

  int _fieldConfidence(String text, double? value) {
    if (value == null || value <= 0) return 0;
    final compact = text.replaceAll(RegExp(r'\s'), '');
    final clean = compact.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (clean.isEmpty || clean.length > 14) return 30;
    return RegExp(r'^[^0-9]*[0-9]+(?:[.,][0-9]+)*[^0-9]*$').hasMatch(compact)
        ? 90
        : 55;
  }

  int _formatConfidence(String upper, String lower) {
    final validUpper = _singleNumericValue(upper, monetary: true) != null;
    final validLower = _singleNumericValue(lower) != null;
    return validUpper && validLower ? 90 : 25;
  }

  DispenseOcrReading _parseLines(List<_OcrLine> ocrLines) {
    final tokens = <_NumberToken>[];
    for (var lineIndex = 0; lineIndex < ocrLines.length; lineIndex++) {
      final line = ocrLines[lineIndex];
      for (final match in RegExp(
        r'[0-9]+(?:[.,][0-9]+)*',
      ).allMatches(line.text)) {
        final raw = match.group(0)!;
        tokens.add(
          _NumberToken(
            value: _parseNumber(raw),
            amountValue: _parseNumber(raw, monetary: true),
            lineIndex: lineIndex,
          ),
        );
      }
    }

    int? litresMilli;
    int? amountCents;
    int? unitPriceCents;
    var litresLabelled = false;
    var amountLabelled = false;
    var priceLabelled = false;

    final labelledLitres = _labelledToken(tokens, ocrLines, _hasLitresLabel);
    if (labelledLitres != null) {
      litresMilli = (labelledLitres.value * 1000).round();
      litresLabelled = true;
    }
    final labelledAmount = _labelledToken(tokens, ocrLines, _hasAmountLabel);
    if (labelledAmount != null) {
      amountCents = (labelledAmount.amountValue * 100).round();
      amountLabelled = true;
    }
    final labelledPrice = _labelledToken(tokens, ocrLines, _hasUnitPriceLabel);
    if (labelledPrice != null) {
      unitPriceCents = (labelledPrice.amountValue * 100).round();
      priceLabelled = true;
    }

    litresMilli ??= _guessLitres(tokens);
    amountCents ??= _guessAmount(tokens);

    if (litresMilli != null &&
        amountCents != null &&
        amountCents != 0 &&
        litresMilli != 0) {
      unitPriceCents ??= ((amountCents / litresMilli) * 1000).round();
    }

    final uncertain = <String>[];
    var confidence = 40;

    if (litresMilli != null) confidence += 20;
    if (amountCents != null) confidence += 20;
    if (unitPriceCents != null) confidence += 10;

    if (litresMilli == null) uncertain.add('Litres');
    if (amountCents == null) uncertain.add('Total amount');
    if (litresMilli != null && !litresLabelled) uncertain.add('Confirm litres');
    if (amountCents != null && !amountLabelled) {
      uncertain.add('Confirm total amount');
    }
    if (unitPriceCents != null && priceLabelled == false && amountCents == 0) {
      unitPriceCents = null;
    }

    if (litresMilli != null &&
        amountCents != null &&
        unitPriceCents != null &&
        priceLabelled) {
      final litres = litresMilli / 1000;
      final amount = amountCents / 100;
      final unitPrice = unitPriceCents / 100;
      final calculated = litres * unitPrice;
      final difference = (calculated - amount).abs();
      final tolerance = max(5.0, amount * 0.05);
      if (difference <= tolerance) {
        confidence += 10;
      } else {
        uncertain.add('Litres, unit price and total do not agree');
        confidence -= 20;
      }
    }

    confidence = confidence.clamp(0, 100);
    return DispenseOcrReading(
      litresMilli: litresMilli,
      amountCents: amountCents,
      unitPriceCents: unitPriceCents,
      unitPriceIsIndependent: priceLabelled,
      confidence: confidence,
      uncertainFields: uncertain,
    );
  }

  _NumberToken? _labelledToken(
    List<_NumberToken> tokens,
    List<_OcrLine> lines,
    bool Function(String) hasLabel,
  ) {
    final candidates = <({int score, _NumberToken token})>[];
    for (final token in tokens) {
      final line = lines[token.lineIndex];
      if (hasLabel(line.text.toLowerCase())) {
        candidates.add((score: 2, token: token));
        continue;
      }

      final lineHeight = line.bounds.height;
      final nearbyLabel = lines.asMap().entries.any((entry) {
        if (entry.key == token.lineIndex ||
            !hasLabel(entry.value.text.toLowerCase())) {
          return false;
        }
        final other = entry.value.bounds;
        final verticalGap = (line.bounds.center.dy - other.center.dy).abs();
        final tolerance = max(24.0, max(lineHeight, other.height) * 2.5);
        return verticalGap <= tolerance;
      });
      if (nearbyLabel) candidates.add((score: 1, token: token));
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.score.compareTo(b.score));
    return candidates.last.token;
  }

  double _parseNumber(String raw, {bool monetary = false}) {
    // Mixed separators use the rightmost separator as decimal; a final 3-digit
    // separator group is handled as thousands for monetary readings.
    final hasComma = raw.contains(',');
    final hasDot = raw.contains('.');
    if (hasComma && hasDot) {
      final decimalSeparator = raw.lastIndexOf(',') > raw.lastIndexOf('.')
          ? ','
          : '.';
      final decimalIndex = raw.lastIndexOf(decimalSeparator);
      final whole = raw
          .substring(0, decimalIndex)
          .replaceAll(RegExp(r'[^0-9]'), '');
      final fraction = raw
          .substring(decimalIndex + 1)
          .replaceAll(RegExp(r'[^0-9]'), '');
      return double.tryParse('$whole.$fraction') ?? 0;
    }

    final separator = hasComma ? ',' : (hasDot ? '.' : null);
    if (separator == null) return double.tryParse(raw) ?? 0;
    final parts = raw.split(separator);
    final groupsAreThousands =
        parts.length > 2 && parts.skip(1).every((part) => part.length == 3);
    if (groupsAreThousands ||
        (monetary && parts.length == 2 && parts.last.length == 3)) {
      return double.tryParse(parts.join()) ?? 0;
    }
    return double.tryParse(raw.replaceAll(',', '.')) ?? 0;
  }

  bool _hasLitresLabel(String text) {
    return RegExp(r'lit|ltr|litre|litres|volume').hasMatch(text);
  }

  bool _hasAmountLabel(String text) {
    return RegExp(r'total|amount|cash|kes|ksh|payment').hasMatch(text);
  }

  bool _hasUnitPriceLabel(String text) {
    return RegExp(r'price|p/l|unit|rate').hasMatch(text);
  }

  int? _guessLitres(List<_NumberToken> tokens) {
    final candidates = tokens
        .map((token) => token.value)
        .where((value) => value > 0 && value <= 300)
        .toList();
    if (candidates.isEmpty) return null;
    final litres = candidates.reduce(min);
    return (litres * 1000).round();
  }

  int? _guessAmount(List<_NumberToken> tokens) {
    final candidates = tokens
        .map((token) => token.amountValue)
        .where((value) => value >= 100)
        .toList();
    if (candidates.isEmpty) return null;
    return (candidates.reduce(max) * 100).round();
  }
}

class _OcrLine {
  const _OcrLine(this.text, this.bounds);

  final String text;
  final Rect bounds;
}

class _NumberToken {
  const _NumberToken({
    required this.value,
    required this.amountValue,
    required this.lineIndex,
  });

  final double value;
  final double amountValue;
  final int lineIndex;
}
