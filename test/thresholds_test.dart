import 'package:flutter_test/flutter_test.dart';
import 'package:timestamp_camera/core/constants/quality_thresholds.dart';
import 'package:timestamp_camera/features/camera/domain/usecases/score_sharpness.dart';

void main() {
  test('blur decision uses the single configured threshold', () {
    expect(ScoreSharpness.isBlurry(QualityThresholds.blurScore - 1), isTrue);
    expect(ScoreSharpness.isBlurry(QualityThresholds.blurScore + 1), isFalse);
  });
}
