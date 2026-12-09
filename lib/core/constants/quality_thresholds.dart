/// Single place for every tunable image-quality threshold.
abstract final class QualityThresholds {
  /// Laplacian variance (on a 256px-wide grayscale thumbnail) below which a
  /// photo is reported as possibly blurry.
  static const double blurScore = 60;

  /// Mean motion magnitude (rad/s gyro + m/s^2 accel deviation, combined)
  /// under which the phone counts as steady.
  static const double steadyMotion = 0.35;

  /// Window used to average motion.
  static const Duration stabilityWindow = Duration(milliseconds: 300);

  /// Longest wait for steadiness when "capture when steady" is on.
  static const Duration maxStabilityWait = Duration(seconds: 1);

  /// Frames captured in burst mode.
  static const int burstFrames = 3;

  /// Exposure time (s) slower than this, or ISO above [lowLightIso], means
  /// low light.
  static const double lowLightExposureSeconds = 1 / 30;
  static const int lowLightIso = 800;

  /// Thumbnail width used for sharpness scoring.
  static const int sharpnessThumbWidth = 256;
}
