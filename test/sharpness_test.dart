import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/core/utils/sharpness.dart';

Uint8List _checker(int w, int h, {int cell = 2}) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      out[y * w + x] = ((x ~/ cell + y ~/ cell) % 2 == 0) ? 0 : 255;
    }
  }
  return out;
}

/// Box blur: simulates a defocused version of [src].
Uint8List _blur(Uint8List src, int w, int h, int radius) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var sum = 0, n = 0;
      for (var dy = -radius; dy <= radius; dy++) {
        for (var dx = -radius; dx <= radius; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          sum += src[yy * w + xx];
          n++;
        }
      }
      out[y * w + x] = sum ~/ n;
    }
  }
  return out;
}

void main() {
  const w = 64, h = 64;

  test('sharp image scores far higher than its blurred copy', () {
    final sharp = _checker(w, h);
    final blurred = _blur(sharp, w, h, 2);
    final sharpScore = laplacianVariance(sharp, w, h);
    final blurScore = laplacianVariance(blurred, w, h);
    expect(sharpScore, greaterThan(blurScore * 5));
  });

  test('flat image has zero sharpness', () {
    expect(laplacianVariance(Uint8List(w * h)..fillRange(0, w * h, 128), w, h), 0);
  });

  test('tiny image returns 0 instead of throwing', () {
    expect(laplacianVariance(Uint8List(4), 2, 2), 0);
  });

  test('rgbaToGray uses luminance weights', () {
    final gray = rgbaToGray(Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255]), 2, 1);
    expect(gray[0], 76);
    expect(gray[1], 149);
  });
}
