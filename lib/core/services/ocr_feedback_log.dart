import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Stores local-only OCR correction records without paths or image data.
class OcrFeedbackLog {
  Future<void> record({
    required DateTime capturedAt,
    required String method,
    required int confidence,
    required int? recognizedAmountCents,
    required int? recognizedLitresMilli,
    required int confirmedAmountCents,
    required int confirmedLitresMilli,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}ocr_feedback.jsonl',
    );
    if (await file.exists() && await file.length() > 512 * 1024) {
      final lines = await file.readAsLines();
      await file.writeAsString(
        '${lines.skip(lines.length > 200 ? lines.length - 200 : 0).join('\n')}\n',
        flush: true,
      );
    }

    final event = <String, Object?>{
      'capturedAt': capturedAt.toUtc().toIso8601String(),
      'method': method,
      'confidence': confidence,
      'recognizedAmountCents': recognizedAmountCents,
      'recognizedLitresMilli': recognizedLitresMilli,
      'confirmedAmountCents': confirmedAmountCents,
      'confirmedLitresMilli': confirmedLitresMilli,
      'corrected':
          recognizedAmountCents != confirmedAmountCents ||
          recognizedLitresMilli != confirmedLitresMilli,
    };
    await file.writeAsString(
      '${jsonEncode(event)}\n',
      mode: FileMode.append,
      flush: true,
    );
  }
}
