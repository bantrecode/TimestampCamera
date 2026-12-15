import 'dart:io';
import 'dart:ui' as ui;

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// On-device text and barcode recognition (ML Kit, bundled models: works offline).
class TextOcr {
  static const _maxSide = 2400;

  /// Reads all text from [imagePath]. Photos larger than [_maxSide] are decoded
  /// at reduced size first so a 50 MP capture does not exhaust memory; label
  /// text stays legible at this size. [width]/[height] are the stored photo size.
  Future<({String text, List<String> barcodes})> recognize(
    String imagePath, {
    required int width,
    required int height,
  }) async {
    final small = await downscale(imagePath, width, height);
    final input = InputImage.fromFilePath(small ?? imagePath);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final scanner = BarcodeScanner();
    try {
      var text = '';
      try {
        text = (await recognizer.processImage(input)).text;
      } catch (_) {
        // text recognition failed: barcodes may still work
      }
      final codes = <String>[];
      try {
        for (final b in await scanner.processImage(input)) {
          final v = (b.rawValue ?? '').trim();
          if (v.isNotEmpty && !codes.contains(v)) codes.add(v);
        }
      } catch (_) {
        // no barcode support: OCR result is still returned
      }
      return (text: text, barcodes: codes);
    } finally {
      await recognizer.close();
      await scanner.close();
      if (small != null) {
        try {
          await File(small).delete();
        } catch (_) {}
      }
    }
  }

  Future<String?> downscale(String path, int width, int height, {int maxSide = _maxSide}) async {
    final longest = width > height ? width : height;
    final limit = maxSide;
    if (longest <= limit || width <= 0 || height <= 0) return null;
    ui.Codec? codec;
    try {
      final bytes = await File(path).readAsBytes();
      final scale = limit / longest;
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: (width * scale).round(),
        targetHeight: (height * scale).round(),
      );
      final img = (await codec.getNextFrame()).image;
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return null;
      final out = File(
        p.join(
          (await getTemporaryDirectory()).path,
          'ocr_${DateTime.now().microsecondsSinceEpoch}.png',
        ),
      );
      await out.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return out.path;
    } catch (_) {
      return null; // fall back to the original file
    } finally {
      codec?.dispose();
    }
  }
}
