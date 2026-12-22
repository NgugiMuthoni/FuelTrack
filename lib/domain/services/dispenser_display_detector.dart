import 'dart:ui' show Rect;

import 'dispenser_ocr_parser.dart';

/// Estimated pixel bounds for the dispenser display found from OCR text boxes.
class DetectedDisplayRegion {
  const DetectedDisplayRegion({
    required this.normalizedBounds,
    required this.confidence,
  });

  final Rect normalizedBounds;
  final int confidence;
}

class DispenserDisplayDetector {
  /// Builds a padded normalized crop around vertically separated numeric lines.
  DetectedDisplayRegion? detect(
    List<PositionedOcrLine> lines, {
    required int imageWidth,
    required int imageHeight,
  }) {
    final numericLines =
        lines.where((line) => RegExp(r'\d').hasMatch(line.text)).toList()
          ..sort((a, b) => a.bounds.center.dy.compareTo(b.bounds.center.dy));
    if (numericLines.length < 2 || imageWidth <= 0 || imageHeight <= 0) {
      return null;
    }

    final upper = numericLines.first.bounds;
    final lower = numericLines.last.bounds;
    if (lower.center.dy - upper.center.dy < imageHeight * 0.04) return null;

    var left = upper.left < lower.left ? upper.left : lower.left;
    var right = upper.right > lower.right ? upper.right : lower.right;
    var top = upper.top;
    var bottom = lower.bottom;
    final horizontalPadding = (right - left) * 0.2;
    final verticalPadding = (bottom - top) * 0.25;
    left = (left - horizontalPadding).clamp(0, imageWidth).toDouble();
    right = (right + horizontalPadding).clamp(0, imageWidth).toDouble();
    top = (top - verticalPadding).clamp(0, imageHeight).toDouble();
    bottom = (bottom + verticalPadding).clamp(0, imageHeight).toDouble();

    if (right - left < imageWidth * 0.08 || bottom - top < imageHeight * 0.08) {
      return null;
    }

    final confidence = numericLines.length == 2 ? 82 : 68;
    return DetectedDisplayRegion(
      normalizedBounds: Rect.fromLTRB(
        left / imageWidth,
        top / imageHeight,
        right / imageWidth,
        bottom / imageHeight,
      ),
      confidence: confidence,
    );
  }
}
