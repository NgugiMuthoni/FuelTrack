import 'package:flutter/services.dart';

class DeviceFileSaver {
  static const MethodChannel _channel = MethodChannel(
    'com.fueltrack/device_storage',
  );

  Future<String> save({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final location = await _channel.invokeMethod<String>('saveToDevice', {
      'bytes': bytes,
      'fileName': fileName,
      'mimeType': mimeType,
    });
    if (location == null || location.isEmpty) {
      throw StateError('The file was saved without a device location');
    }
    return location;
  }
}
