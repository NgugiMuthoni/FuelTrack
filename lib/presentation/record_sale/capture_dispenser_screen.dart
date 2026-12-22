import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/dispenser_image_preprocessor.dart';
import '../../../domain/services/dispenser_ocr_parser.dart';
import '../../../domain/services/dispenser_recognition_service.dart';

/// Return value containing the original photo and any recognized readings.
class CapturedDispense {
  const CapturedDispense({
    required this.originalPhotoPath,
    required this.reading,
  });

  final String originalPhotoPath;
  final DispenseOcrReading reading;
}

class CaptureDispenserScreen extends StatefulWidget {
  const CaptureDispenserScreen({super.key});

  @override
  State<CaptureDispenserScreen> createState() => _CaptureDispenserScreenState();
}

class _CaptureDispenserScreenState extends State<CaptureDispenserScreen> {
  final DispenserRecognitionService _recognition =
      DispenserRecognitionService();
  final DispenserImagePreprocessor _preprocessor = DispenserImagePreprocessor();
  CameraController? _controller;
  File? _capturedPhoto;
  DispenseOcrReading? _reading;
  String? _error;
  bool _busy = false;
  bool _adjustingCrop = false;
  double _photoAspectRatio = 1;
  Offset? _cropStart;
  Rect? _manualCrop;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('No camera available');
      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      try {
        await controller.setFocusMode(FocusMode.auto);
        await controller.setExposureMode(ExposureMode.auto);
      } catch (_) {
        // Some camera devices do not support changing these modes.
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _recognition.dispose();
    super.dispose();
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    // Capture first, then run local ML Kit recognition on the original photo.
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await controller.takePicture();
      final size = await _preprocessor.imageSize(photo.path);
      if (!mounted) return;
      setState(() {
        _capturedPhoto = File(photo.path);
        _photoAspectRatio = size.width / size.height;
        _reading = null;
        _manualCrop = null;
        _adjustingCrop = false;
      });
      try {
        final reading = await _recognition.recognize(photo.path);
        if (mounted) setState(() => _reading = reading);
      } catch (error) {
        if (mounted) {
          setState(
            () => _error =
                'OCR failed; use manual entry or adjust the crop: $error',
          );
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Capture or OCR failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recognizeManualCrop() async {
    final photo = _capturedPhoto;
    final crop = _manualCrop;
    if (photo == null || crop == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final reading = await _recognition.recognize(
        photo.path,
        manualCrop: crop,
      );
      if (mounted) {
        setState(() {
          _reading = reading;
          _adjustingCrop = false;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Crop recognition failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _retake() {
    setState(() {
      _capturedPhoto = null;
      _reading = null;
      _manualCrop = null;
      _cropStart = null;
      _adjustingCrop = false;
      _error = null;
    });
  }

  void _continue() {
    final photo = _capturedPhoto;
    if (photo == null) return;
    Navigator.pop(
      context,
      CapturedDispense(
        originalPhotoPath: photo.path,
        reading:
            _reading ??
            const DispenseOcrReading(
              litresMilli: null,
              amountCents: null,
              confidence: 0,
              uncertainFields: ['Enter both values manually'],
            ),
      ),
    );
  }

  Offset _normalizedPosition(Offset localPosition, Size size) {
    return Offset(
      (localPosition.dx / size.width).clamp(0.0, 1.0),
      (localPosition.dy / size.height).clamp(0.0, 1.0),
    );
  }

  void _updateCrop(Offset currentPosition, Size size) {
    final start = _cropStart;
    if (start == null) return;
    final current = _normalizedPosition(currentPosition, size);
    final left = start.dx < current.dx ? start.dx : current.dx;
    final top = start.dy < current.dy ? start.dy : current.dy;
    final right = start.dx > current.dx ? start.dx : current.dx;
    final bottom = start.dy > current.dy ? start.dy : current.dy;
    setState(() => _manualCrop = Rect.fromLTRB(left, top, right, bottom));
  }

  @override
  Widget build(BuildContext context) {
    final photo = _capturedPhoto;
    return Scaffold(
      appBar: AppBar(
        title: Text(photo == null ? 'Scan dispenser' : 'Review dispenser'),
        actions: [
          if (photo != null)
            IconButton(
              tooltip: 'Retake photo',
              onPressed: _busy ? null : _retake,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: photo == null ? _buildCameraView() : _buildPhotoReview(photo),
      ),
    );
  }

  Widget _buildCameraView() {
    final controller = _controller;
    if (controller == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Text(_error!),
      );
    }
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [CameraPreview(controller), const _ScanGuide()],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              const Text(
                'Keep the complete display inside the guide. Avoid glare; tilt slightly if reflections cover the digits.',
                textAlign: TextAlign.center,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _capture,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt),
                label: Text(_busy ? 'Reading display...' : 'Capture display'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoReview(File photo) {
    final reading = _reading;
    return Column(
      children: [
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final height = constraints.maxHeight;
                final displayWidth = width < height * _photoAspectRatio
                    ? width
                    : height * _photoAspectRatio;
                final displayHeight = displayWidth / _photoAspectRatio;
                return SizedBox(
                  width: displayWidth,
                  height: displayHeight,
                  child: GestureDetector(
                    onPanStart: _adjustingCrop
                        ? (details) => setState(() {
                            _cropStart = _normalizedPosition(
                              details.localPosition,
                              Size(displayWidth, displayHeight),
                            );
                            _manualCrop = null;
                          })
                        : null,
                    onPanUpdate: _adjustingCrop
                        ? (details) => _updateCrop(
                            details.localPosition,
                            Size(displayWidth, displayHeight),
                          )
                        : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(photo, fit: BoxFit.fill),
                        if (_adjustingCrop)
                          CustomPaint(
                            painter: _CropOverlayPainter(_manualCrop),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_adjustingCrop) ...[
                const Text(
                  'Drag around the complete display, including both rows.',
                ),
                const SizedBox(height: 8),
              ] else ...[
                _ReadingSummary(reading: reading),
                const SizedBox(height: 8),
              ],
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_adjustingCrop)
                    FilledButton.icon(
                      onPressed: _busy || (_manualCrop?.width ?? 0) < 0.08
                          ? null
                          : _recognizeManualCrop,
                      icon: const Icon(Icons.crop),
                      label: Text(
                        _busy ? 'Reading crop...' : 'Read selected crop',
                      ),
                    )
                  else ...[
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _adjustingCrop = true;
                              _manualCrop = null;
                            }),
                      icon: const Icon(Icons.crop),
                      label: const Text('Adjust crop'),
                    ),
                    FilledButton.icon(
                      onPressed: _busy ? null : _continue,
                      icon: const Icon(Icons.check),
                      label: const Text('Use values'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScanGuide extends StatelessWidget {
  const _ScanGuide();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth * 0.86;
        final height = constraints.maxHeight * 0.38;
        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  const Expanded(
                    child: Center(
                      child: Text(
                        'TOP  ·  CASH AMOUNT',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Container(height: 1, color: Colors.white70),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'BOTTOM  ·  LITRES',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReadingSummary extends StatelessWidget {
  const _ReadingSummary({required this.reading});

  final DispenseOcrReading? reading;

  @override
  Widget build(BuildContext context) {
    if (reading == null ||
        reading!.litresMilli == null ||
        reading!.amountCents == null) {
      return const Text(
        'Could not confidently read both rows. Adjust the crop or continue to manual entry.',
        textAlign: TextAlign.center,
      );
    }
    final result = reading!;
    return Column(
      children: [
        Text(
          'FUEL AMOUNT  KSh ${(result.amountCents! / 100).toStringAsFixed(2)}',
        ),
        Text(
          'LITRES SOLD  ${(result.litresMilli! / 1000).toStringAsFixed(3)} L',
        ),
        const SizedBox(height: 4),
        Text(
          'Confidence ${result.confidence}% · ${result.method == 'position' ? 'Position-based' : 'Full-screen fallback'}',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        if (result.uncertainFields.isNotEmpty)
          Text(
            'Check: ${result.uncertainFields.join(', ')}',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter(this.crop);

  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    final selected = crop;
    if (selected == null) return;
    final rect = Rect.fromLTRB(
      selected.left * size.width,
      selected.top * size.height,
      selected.right * size.width,
      selected.bottom * size.height,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.lightGreenAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.crop != crop;
}
