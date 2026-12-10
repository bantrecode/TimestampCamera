# native_camera

Native still-photo camera for Flutter: **CameraX** on Android, **AVFoundation** on iOS.
Built to get the highest image quality the device can produce, and to stamp a
watermark on the *full-resolution* file natively (never a screenshot of the preview).

## Dart API

```dart
final camera = MethodChannelNativeCamera();

final lenses = await camera.getAvailableLenses();      // main / ultraWide / tele / front
final textureId = await camera.createPreview(const CameraConfig(quality: CaptureQuality.max));
camera.stateStream.listen((s) { /* zoom range, rotation, EV range, texture size */ });

await camera.setZoom(2.0);
await camera.focusAt(0.5, 0.5);                         // normalised, upright preview space
await camera.lockFocusExposure(true);
await camera.setExposureCompensation(1.0);              // EV
await camera.setFlashMode(FlashMode.auto);

final shot = await camera.capture(const CaptureOptions(outputDir: '/path/cache'));
final stamped = await camera.applyWatermark(WatermarkRequest(
  inputPath: shot.path, outputPath: '/path/out.jpg',
  lines: ['07/03/2026 15:04:09', '10.7769, 106.7009'],
  fontScale: 0.028,  // text height as a fraction of image width
));
await camera.dispose();
```

| Method | Notes |
|---|---|
| `getAvailableLenses()` | `CameraLens(id, kind, facing, maxWidth, maxHeight, zoomRatio)` |
| `createPreview(CameraConfig)` | Returns a Flutter texture id. `quality: max` selects the largest still size and `CAPTURE_MODE_MAXIMIZE_QUALITY` / `.quality` prioritisation. `enableExtensions` turns on HDR/Auto (Android, when supported). |
| `capture(CaptureOptions)` | JPEG quality 97 in max mode (>= 95). EXIF and orientation preserved. iOS can return HEIC. |
| `applyWatermark(WatermarkRequest)` | Draws on the full-res file in a background thread. Honours EXIF orientation, copies EXIF, writes GPS + capture time. |
| `stateStream` | `CameraState`: ready, zoom/min/max, EV range, preview size, `rotationDegrees` (apply as `RotatedBox`), `mirrored`. |

Errors are thrown as `NativeCameraException(code, message)`.

## Platform notes

**Android** — `minSdk 24`. CameraX 1.4.2. Preview via `SurfaceProducer`. Capture rotation follows the device's physical orientation (the Activity can stay portrait-locked). Camera permission must be granted by the host app first.

**iOS** — iOS 16+. Uses `maxPhotoDimensions` and virtual devices (Triple / DualWide / Dual) when present. Preview frames are delivered via `FlutterTexture`. **Not yet compiled** — see `docs/TESTING.md` for the Mac checklist.

## Tests

`flutter test` covers the Dart layer (model parsing, channel mapping, error mapping). Real camera behaviour needs a physical device.

## Video (Android)

```dart
await camera.setMode(CaptureMode.video);          // rebinds Preview + VideoCapture (16:9)
await camera.startRecording(outputDir: dir, audio: true);
final raw = await camera.stopRecording();         // CaptureResult with durationMs
final out = await camera.applyVideoWatermark(VideoWatermarkRequest(
  inputPath: raw.path, outputPath: target,
  frames: linesPerSecond,                          // List<List<String>>, index = second
));
await camera.videoThumbnail(out.path, thumbPath);
```

`setMode(CaptureMode.photo)` returns to the max-resolution still configuration. Implemented on Android (CameraX + Media3) and iOS (AVFoundation; written but not yet compiled).
