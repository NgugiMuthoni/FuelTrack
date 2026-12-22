import 'dart:io';
import 'dart:ui' show Rect;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/services/dispenser_image_preprocessor.dart';
import 'dispenser_display_detector.dart';
import 'dispenser_ocr_parser.dart';
import 'dispenser_reading_validator.dart';

/// Coordinates ML Kit recognition, crop preprocessing, parsing, and validation.
class DispenserRecognitionService {
  DispenserRecognitionService({
    TextRecognizer? recognizer,
    DispenserImagePreprocessor? preprocessor,
  }) : _recognizer =
           recognizer ?? TextRecognizer(script: TextRecognitionScript.latin),
       _preprocessor = preprocessor ?? DispenserImagePreprocessor();

  final TextRecognizer _recognizer;
  final DispenserImagePreprocessor _preprocessor;
  final DispenserOcrParser _parser = DispenserOcrParser();
  final DispenserDisplayDetector _detector = DispenserDisplayDetector();
  final DispenserReadingValidator _validator = DispenserReadingValidator();
  final Map<String, RecognizedText> _fullScreenCache = {};

  Future<DispenseOcrReading> recognize(
    String originalPath, {
    Rect? manualCrop,
  }) async {
    String? processedPath;
    try {
      // Cache the full-screen result because manual-crop retries should reuse it.
      var originalText = _fullScreenCache[originalPath];
      if (originalText == null) {
        _fullScreenCache.clear();
        originalText = await _recognizeFile(originalPath);
        _fullScreenCache[originalPath] = originalText;
      }
      final originalSize = await _preprocessor.imageSize(originalPath);
      final originalLines = _positionedLines(originalText);
      final detected = manualCrop == null
          ? _detector.detect(
              originalLines,
              imageWidth: originalSize.width,
              imageHeight: originalSize.height,
            )
          : null;
      final crop = manualCrop ?? detected?.normalizedBounds;
      DispenseOcrReading? specialized;

      if (crop != null) {
        // Specialized recognition improves accuracy by processing only the display region.
        processedPath = await _preprocessor.createProcessedCopy(
          originalPath,
          normalizedCrop: crop,
        );
        final processedText = await _recognizeFile(processedPath);
        final processedSize = await _preprocessor.imageSize(processedPath);
        final parsed = _parser.parsePositionedLines(
          _positionedLines(processedText),
          imageHeight: processedSize.height,
        );
        specialized = _validator.assess(
          parsed,
          displayRegionConfidence: manualCrop != null
              ? 92
              : detected!.confidence,
        );
      }

      final fallback = _parser.parse(originalText);
      if (specialized != null && specialized.isHighConfidence) {
        return specialized;
      }
      if (fallback.litresMilli != null &&
          fallback.amountCents != null &&
          fallback.confidence > (specialized?.confidence ?? 0)) {
        return fallback;
      }
      return specialized ?? fallback;
    } finally {
      if (processedPath != null) {
        try {
          await File(processedPath).delete();
        } on FileSystemException {
          // Temporary OCR copies are best-effort cleanup.
        }
      }
    }
  }

  Future<void> dispose() async {
    _fullScreenCache.clear();
    await _recognizer.close();
  }

  Future<RecognizedText> _recognizeFile(String path) {
    return _recognizer.processImage(InputImage.fromFilePath(path));
  }

  List<PositionedOcrLine> _positionedLines(RecognizedText text) {
    return [
      for (final block in text.blocks)
        for (final line in block.lines)
          if (line.text.trim().isNotEmpty)
            PositionedOcrLine(text: line.text.trim(), bounds: line.boundingBox),
    ];
  }
}
