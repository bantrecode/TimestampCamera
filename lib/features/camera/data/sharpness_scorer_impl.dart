import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../core/constants/quality_thresholds.dart';
import '../../../core/utils/sharpness.dart';
import '../domain/usecases/score_sharpness.dart';

/// Decodes a small thumbnail (native decoder, off the UI thread) and runs
/// the Laplacian-variance metric on it.
class SharpnessScorerImpl implements SharpnessScorer {
  @override
  Future<double> score(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: QualityThresholds.sharpnessThumbWidth);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = image.width;
      final h = image.height;
      image.dispose();
      codec.dispose();
      if (data == null) return double.infinity;
      final gray = rgbaToGray(Uint8List.view(data.buffer), w, h);
      return laplacianVariance(gray, w, h);
    } catch (_) {
      // Unknown quality should never trigger a false blur warning.
      return double.infinity;
    }
  }
}
