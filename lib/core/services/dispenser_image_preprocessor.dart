import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

/// Simple display-photo size for convenience.
class ImagePixelSize {
  const ImagePixelSize(this.width, this.height);

  final int width;
  final int height;
}

class DispenserImagePreprocessor {
  Future<ImagePixelSize> imageSize(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final size = ImagePixelSize(frame.image.width, frame.image.height);
      frame.image.dispose();
      return size;
    } finally {
      codec.dispose();
    }
  }

  Future<String> createProcessedCopy(
    String sourcePath, {
    required ui.Rect normalizedCrop,
  }) async {
    // Crop, convert to grayscale, and enlarge the temporary image for OCR only.
    final bytes = await File(sourcePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    ui.Image? decoded;
    ui.Image? output;
    try {
      decoded = (await codec.getNextFrame()).image;
      final crop = _pixelCrop(normalizedCrop, decoded.width, decoded.height);
      final outputWidth = math.min((crop.width * 1.25).round(), 2200);
      final outputHeight = math.min((crop.height * 1.25).round(), 2200);
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final paint = ui.Paint()
        ..filterQuality = ui.FilterQuality.high
        ..colorFilter = const ui.ColorFilter.matrix(<double>[
          0.344,
          0.673,
          0.131,
          0,
          0,
          0.344,
          0.673,
          0.131,
          0,
          0,
          0.344,
          0.673,
          0.131,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
      canvas.drawImageRect(
        decoded,
        crop,
        ui.Rect.fromLTWH(0, 0, outputWidth.toDouble(), outputHeight.toDouble()),
        paint,
      );
      output = await recorder.endRecording().toImage(outputWidth, outputHeight);
      final png = await output.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw StateError('Could not encode the processed image');

      final directory = await getTemporaryDirectory();
      final processedFile = File(
        '${directory.path}${Platform.pathSeparator}fueltrack_ocr_${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await processedFile.writeAsBytes(png.buffer.asUint8List(), flush: true);
      return processedFile.path;
    } finally {
      decoded?.dispose();
      output?.dispose();
      codec.dispose();
    }
  }

  ui.Rect _pixelCrop(ui.Rect normalized, int width, int height) {
    final left = normalized.left.clamp(0.0, 1.0) * width;
    final top = normalized.top.clamp(0.0, 1.0) * height;
    final right = normalized.right.clamp(0.0, 1.0) * width;
    final bottom = normalized.bottom.clamp(0.0, 1.0) * height;
    final crop = ui.Rect.fromLTRB(
      left,
      top,
      right,
      bottom,
    ).intersect(ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    if (crop.width < 2 || crop.height < 2) {
      throw ArgumentError('The selected crop is too small');
    }
    return crop;
  }
}
