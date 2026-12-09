import 'models.dart';

/// Unified camera API implemented natively on Android (CameraX) and
/// iOS (AVFoundation).
abstract class NativeCamera {
  Future<List<CameraLens>> getAvailableLenses();

  /// Starts the preview and returns the Flutter texture id.
  Future<int> createPreview(CameraConfig config);
  Future<void> setLens(String lensId);
  Future<void> setFlashMode(FlashMode mode);
  Future<void> setZoom(double zoom);

  /// Tap-to-focus; [x] and [y] are normalised 0..1 in preview space.
  Future<void> focusAt(double x, double y);
  Future<void> lockFocusExposure(bool locked);
  Future<void> setExposureCompensation(double ev);
  Future<CaptureResult> capture(CaptureOptions options);

  /// Draws watermark text on the full-resolution file natively.
  Future<CaptureResult> applyWatermark(WatermarkRequest request);
  Future<void> dispose();
  Stream<CameraState> get stateStream;
}
