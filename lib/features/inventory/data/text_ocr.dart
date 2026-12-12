import 'dart:io';
import 'dart:ui' as ui;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// On-device text recognition (ML Kit, bundled Latin model: works offline).
class TextOcr {
  static const _maxSide = 2400;

  /// Reads all text from [imagePath]. Photos larger than [_maxSide] are decoded
  /// at reduced size first so a 50 MP capture does not exhaust memory; label
  /// text stays legible at this size. [width]/[height] are the stored photo size.
  Future<String> recognize(String imagePath, {required int width, required int height}) async {
    final small = await _downscale(imagePath, width, height);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(small ?? imagePath));
      return result.text;
    } finally {
      await recognizer.close();
      if (small != null) {
        try {
          await File(small).delete();
        } catch (_) {}
      }
    }
  }

  Future<String?> _downscale(String path, int width, int height) async {
    final longest = width > height ? width : height;
    if (longest <= _maxSide || width <= 0 || height <= 0) return null;
    ui.Codec? codec;
    try {
      final bytes = await File(path).readAsBytes();
      final scale = _maxSide / longest;
      codec = await ui.instantiateImageCodec(bytes, targetWidth: (width * scale).round(), targetHeight: (height * scale).round());
      final img = (await codec.getNextFrame()).image;
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return null;
      final out = File(p.join((await getTemporaryDirectory()).path, 'ocr_${DateTime.now().microsecondsSinceEpoch}.png'));
      await out.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return out.path;
    } catch (_) {
      return null; // fall back to the original file
    } finally {
      codec?.dispose();
    }
  }
}
