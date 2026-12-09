import '../../../../core/constants/quality_thresholds.dart';

/// Computes a sharpness score for an image file.
abstract class SharpnessScorer {
  Future<double> score(String path);
}

class ScoreSharpness {
  const ScoreSharpness(this._scorer);
  final SharpnessScorer _scorer;

  Future<double> call(String path) => _scorer.score(path);

  static bool isBlurry(double score) => score < QualityThresholds.blurScore;
}
