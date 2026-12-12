import '../../../../core/result/result.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../entities/camera_entities.dart';

abstract class CameraRepository {
  Future<Result<List<LensOption>>> lenses();
  Future<Result<void>> start({String? lensId, required PhotoQuality quality, required bool extensions});
  Future<Result<void>> setLens(String lensId);
  Future<void> setFlash(FlashSetting mode);
  Future<void> setZoom(double zoom);
  Future<void> focusAt(double x, double y);
  Future<void> lockFocus(bool locked);
  Future<void> setExposure(double ev);
  Future<Result<CapturedFrame>> capture({required PhotoQuality quality, required PhotoFormat format});
  Future<Result<CapturedFrame>> stamp(StampRequest request);
  Future<void> stop();
  Stream<CameraStatus> get status;

  // ---- Video ----

  /// Rebinds the camera for stills or video.
  Future<Result<void>> setMode(CaptureMode mode);

  /// Sets the output frame ratio (width:height) of photos and videos.
  Future<Result<void>> setAspect(int width, int height);
  Future<Result<void>> startRecording({required bool audio});
  Future<Result<VideoClip>> stopRecording();

  /// Burns the watermark into [VideoStampRequest.inputPath].
  Future<Result<VideoClip>> stampVideo(VideoStampRequest request);

  /// Writes a small JPEG still of the video; returns its path.
  Future<Result<String>> videoThumbnail(String videoPath, String outputPath);
}
