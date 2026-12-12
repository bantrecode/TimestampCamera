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

  /// Rebinds the camera for stills ([CaptureMode.photo]) or video. Photo mode
  /// keeps the maximum still resolution; video mode records 16:9.
  Future<void> setMode(CaptureMode mode);

  /// Sets the output frame ratio (width:height, upright) for photos and
  /// videos, e.g. 3:4 (full frame), 1:1, 16:9. Android only for now.
  Future<void> setAspect(int width, int height);

  /// Starts recording a video into [outputDir] (app cache when null).
  Future<void> startRecording({String? outputDir, bool audio = true});

  /// Stops recording and returns the finished (not yet watermarked) file.
  Future<CaptureResult> stopRecording();

  /// Burns the watermark into a recorded video (re-encodes to H.264).
  Future<CaptureResult> applyVideoWatermark(VideoWatermarkRequest request);

  /// Writes a small JPEG still of the video to [outputPath].
  Future<CaptureResult> videoThumbnail(String inputPath, String outputPath, {int maxSide = 640});
  Future<void> dispose();
  Stream<CameraState> get stateStream;
}
