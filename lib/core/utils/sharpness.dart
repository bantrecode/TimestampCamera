import 'dart:math' as math;
import 'dart:typed_data';

/// Variance of the Laplacian of a grayscale image: higher means sharper.
///
/// [gray] holds one luminance byte per pixel, row-major.
double laplacianVariance(Uint8List gray, int width, int height) {
  if (width < 3 || height < 3 || gray.length < width * height) return 0;
  var sum = 0.0;
  var sumSq = 0.0;
  var n = 0;
  for (var y = 1; y < height - 1; y++) {
    final row = y * width;
    for (var x = 1; x < width - 1; x++) {
      final i = row + x;
      final v = 4 * gray[i] - gray[i - 1] - gray[i + 1] - gray[i - width] - gray[i + width];
      sum += v;
      sumSq += v * v;
      n++;
    }
  }
  final mean = sum / n;
  return math.max(0, sumSq / n - mean * mean);
}

/// Converts RGBA bytes to luminance bytes (Rec. 601).
Uint8List rgbaToGray(Uint8List rgba, int width, int height) {
  final out = Uint8List(width * height);
  for (var i = 0, p = 0; i < out.length; i++, p += 4) {
    out[i] = ((rgba[p] * 299 + rgba[p + 1] * 587 + rgba[p + 2] * 114) ~/ 1000);
  }
  return out;
}
