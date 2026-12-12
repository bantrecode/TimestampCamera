import 'package:native_camera/native_camera.dart' as nc;

import '../../../core/result/result.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../domain/entities/camera_entities.dart';
import '../domain/repositories/camera_repository.dart';

/// Adapts the native_camera plugin to the domain [CameraRepository].
class CameraRepositoryImpl implements CameraRepository {
  CameraRepositoryImpl(this._native, this._cacheDir);

  final nc.NativeCamera _native;
  final Future<String> Function() _cacheDir;

  @override
  Future<Result<List<LensOption>>> lenses() => guardResult(() async {
        final list = await _native.getAvailableLenses();
        return list
            .map((l) => LensOption(
                  id: l.id,
                  type: switch (l.kind) {
                    nc.LensKind.main => LensType.main,
                    nc.LensKind.ultraWide => LensType.ultraWide,
                    nc.LensKind.tele => LensType.tele,
                    nc.LensKind.front => LensType.front,
                  },
                  zoomRatio: l.zoomRatio,
                  maxWidth: l.maxWidth,
                  maxHeight: l.maxHeight,
                ))
            .toList();
      });

  @override
  Future<Result<void>> start({String? lensId, required PhotoQuality quality, required bool extensions}) =>
      guardResult(() async {
        await _native.createPreview(nc.CameraConfig(
          lensId: lensId,
          quality: quality == PhotoQuality.max ? nc.CaptureQuality.max : nc.CaptureQuality.balanced,
          enableExtensions: extensions,
        ));
      }, code: FailureCode.cameraBusy);

  @override
  Future<Result<void>> setLens(String lensId) => guardResult(() => _native.setLens(lensId));

  @override
  Future<void> setFlash(FlashSetting mode) => _native.setFlashMode(nc.FlashMode.values.byName(mode.name));

  @override
  Future<void> setZoom(double zoom) => _native.setZoom(zoom);

  @override
  Future<void> focusAt(double x, double y) => _native.focusAt(x, y);

  @override
  Future<void> lockFocus(bool locked) => _native.lockFocusExposure(locked);

  @override
  Future<void> setExposure(double ev) => _native.setExposureCompensation(ev);

  @override
  Future<Result<CapturedFrame>> capture({required PhotoQuality quality, required PhotoFormat format}) =>
      guardResult(() async {
        final dir = await _cacheDir();
        final r = await _native.capture(nc.CaptureOptions(
          quality: quality == PhotoQuality.max ? nc.CaptureQuality.max : nc.CaptureQuality.balanced,
          format: format == PhotoFormat.heic ? nc.ImageFormat.heic : nc.ImageFormat.jpeg,
          outputDir: dir,
        ));
        return CapturedFrame(path: r.path, width: r.width, height: r.height, sizeBytes: r.fileSizeBytes);
      }, code: FailureCode.captureFailed);

  @override
  Future<Result<CapturedFrame>> stamp(StampRequest r) => guardResult(() async {
        final out = await _native.applyWatermark(nc.WatermarkRequest(
          inputPath: r.inputPath,
          outputPath: r.outputPath,
          lines: r.lines,
          fontScale: r.fontScale,
          textColor: r.textColor,
          backgroundColor: r.backgroundColor,
          opacity: r.opacity,
          position: r.position,
          align: r.align,
          bold: r.bold,
          latitude: r.latitude,
          longitude: r.longitude,
          altitude: r.altitude,
          timestampMillis: r.timestampMillis,
          logoPath: r.logoPath,
          font: r.font,
          marginScale: r.marginScale,
          logoPlacement: r.logoPlacement,
          logoSize: r.logoSize,
          logoOpacity: r.logoOpacity,
          minimapPath: r.minimapPath,
          minimapPlacement: r.minimapPlacement,
          minimapSize: r.minimapSize,
        ));
        return CapturedFrame(path: out.path, width: out.width, height: out.height, sizeBytes: out.fileSizeBytes);
      }, code: FailureCode.watermarkFailed);

  @override
  Future<Result<void>> setMode(CaptureMode mode) =>
      guardResult(() => _native.setMode(nc.CaptureMode.values.byName(mode.name)), code: FailureCode.cameraBusy);

  @override
  Future<Result<void>> setAspect(int width, int height) =>
      guardResult(() => _native.setAspect(width, height), code: FailureCode.cameraBusy);

  @override
  Future<Result<void>> startRecording({required bool audio}) => guardResult(() async {
        final dir = await _cacheDir();
        await _native.startRecording(outputDir: dir, audio: audio);
      }, code: FailureCode.captureFailed);

  VideoClip _clip(nc.CaptureResult r) =>
      VideoClip(path: r.path, width: r.width, height: r.height, sizeBytes: r.fileSizeBytes, durationMs: r.durationMs);

  @override
  Future<Result<VideoClip>> stopRecording() async {
    final r = await guardResult(() async => _clip(await _native.stopRecording()), code: FailureCode.captureFailed);
    final f = r.failureOrNull;
    // A tap-tap on the record button produces no frames.
    if (f != null && (f.detail ?? '').contains('record_too_short')) return const Err(Failure(FailureCode.recordTooShort));
    return r;
  }

  @override
  Future<Result<VideoClip>> stampVideo(VideoStampRequest r) => guardResult(() async {
        final out = await _native.applyVideoWatermark(nc.VideoWatermarkRequest(
          inputPath: r.inputPath,
          outputPath: r.outputPath,
          frames: r.frames,
          fontScale: r.fontScale,
          textColor: r.textColor,
          opacity: r.opacity,
          position: r.position,
          align: r.align,
          bold: r.bold,
          logoPath: r.logoPath,
          font: r.font,
          marginScale: r.marginScale,
          logoPlacement: r.logoPlacement,
          logoSize: r.logoSize,
          logoOpacity: r.logoOpacity,
        ));
        return _clip(out);
      }, code: FailureCode.watermarkFailed);

  @override
  Future<Result<String>> videoThumbnail(String videoPath, String outputPath) =>
      guardResult(() async => (await _native.videoThumbnail(videoPath, outputPath)).path);

  @override
  Future<void> stop() => _native.dispose();

  @override
  Stream<CameraStatus> get status => _native.stateStream.map((s) => CameraStatus(
        ready: s.isReady,
        textureId: s.textureId,
        previewWidth: s.previewWidth,
        previewHeight: s.previewHeight,
        rotationDegrees: s.rotationDegrees,
        frameAspect: s.frameAspect,
        mirrored: s.mirrored,
        zoom: s.zoom,
        minZoom: s.minZoom,
        maxZoom: s.maxZoom,
        minEv: s.minEv,
        maxEv: s.maxEv,
        activeLensId: s.activeLensId,
      ));
}
