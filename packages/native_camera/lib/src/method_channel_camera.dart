import 'dart:async';

import 'package:flutter/services.dart';

import 'models.dart';
import 'native_camera_base.dart';

/// [NativeCamera] backed by a MethodChannel + EventChannel.
class MethodChannelNativeCamera implements NativeCamera {
  MethodChannelNativeCamera({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel('native_camera'),
        _events = eventChannel ?? const EventChannel('native_camera/state');

  final MethodChannel _method;
  final EventChannel _events;
  Stream<CameraState>? _stateStream;

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on PlatformException catch (e) {
      throw NativeCameraException(e.code, e.message);
    }
  }

  @override
  Future<List<CameraLens>> getAvailableLenses() => _guard(() async {
        final raw = await _method.invokeListMethod<Map<Object?, Object?>>(
                'getAvailableLenses') ??
            const [];
        return raw.map(CameraLens.fromMap).toList();
      });

  @override
  Future<int> createPreview(CameraConfig config) => _guard(() async {
        final id = await _method.invokeMethod<int>(
            'createPreview', config.toMap());
        return id ?? -1;
      });

  @override
  Future<void> setLens(String lensId) =>
      _guard(() => _method.invokeMethod('setLens', {'lensId': lensId}));

  @override
  Future<void> setFlashMode(FlashMode mode) =>
      _guard(() => _method.invokeMethod('setFlashMode', {'mode': mode.name}));

  @override
  Future<void> setZoom(double zoom) =>
      _guard(() => _method.invokeMethod('setZoom', {'zoom': zoom}));

  @override
  Future<void> focusAt(double x, double y) =>
      _guard(() => _method.invokeMethod('focusAt', {'x': x, 'y': y}));

  @override
  Future<void> lockFocusExposure(bool locked) => _guard(
      () => _method.invokeMethod('lockFocusExposure', {'locked': locked}));

  @override
  Future<void> setExposureCompensation(double ev) =>
      _guard(() => _method.invokeMethod('setExposure', {'ev': ev}));

  @override
  Future<CaptureResult> capture(CaptureOptions options) => _guard(() async {
        final map = await _method.invokeMapMethod<Object?, Object?>(
            'capture', options.toMap());
        return CaptureResult.fromMap(map!);
      });

  @override
  Future<CaptureResult> applyWatermark(WatermarkRequest request) =>
      _guard(() async {
        final map = await _method.invokeMapMethod<Object?, Object?>(
            'applyWatermark', request.toMap());
        return CaptureResult.fromMap(map!);
      });

  @override
  Future<void> setMode(CaptureMode mode) =>
      _guard(() => _method.invokeMethod('setMode', {'mode': mode.name}));

  @override
  Future<void> setAspect(int width, int height) =>
      _guard(() => _method.invokeMethod('setAspect', {'w': width, 'h': height}));

  @override
  Future<void> startRecording({String? outputDir, bool audio = true}) => _guard(
      () => _method.invokeMethod('startRecording', {'outputDir': outputDir, 'audio': audio}));

  @override
  Future<CaptureResult> stopRecording() => _guard(() async {
        final map = await _method.invokeMapMethod<Object?, Object?>('stopRecording');
        return CaptureResult.fromMap(map!);
      });

  @override
  Future<CaptureResult> applyVideoWatermark(VideoWatermarkRequest request) => _guard(() async {
        final map = await _method.invokeMapMethod<Object?, Object?>('applyVideoWatermark', request.toMap());
        return CaptureResult.fromMap(map!);
      });

  @override
  Future<CaptureResult> videoThumbnail(String inputPath, String outputPath, {int maxSide = 640}) =>
      _guard(() async {
        final map = await _method.invokeMapMethod<Object?, Object?>(
            'videoThumbnail', {'inputPath': inputPath, 'outputPath': outputPath, 'maxSide': maxSide});
        return CaptureResult.fromMap(map!);
      });

  @override
  Future<void> dispose() => _guard(() => _method.invokeMethod('dispose'));

  @override
  Stream<CameraState> get stateStream => _stateStream ??= _events
      .receiveBroadcastStream()
      .map((e) => CameraState.fromMap(e as Map<Object?, Object?>));
}
