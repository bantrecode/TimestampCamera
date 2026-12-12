/// Direction a physical or logical lens faces.
enum LensFacing { back, front }

/// Kind of lens, used to offer 0.5x / 1x / 2x style switching.
enum LensKind { main, ultraWide, tele, front }

/// Flash behaviour.
enum FlashMode { off, auto, on, torch }

/// Output encoding of the captured still.
enum ImageFormat { jpeg, heic }

/// Quality preset. [max] always requests the biggest sensor output.
enum CaptureQuality { max, balanced }

/// Whether the camera is set up for stills (max resolution) or video.
enum CaptureMode { photo, video }

/// A selectable lens.
class CameraLens {
  const CameraLens({
    required this.id,
    required this.kind,
    required this.facing,
    this.maxWidth = 0,
    this.maxHeight = 0,
    this.zoomRatio = 1.0,
  });

  factory CameraLens.fromMap(Map<Object?, Object?> map) => CameraLens(
        id: map['id']! as String,
        kind: LensKind.values.byName(map['kind']! as String),
        facing: LensFacing.values.byName(map['facing']! as String),
        maxWidth: (map['maxWidth'] as num?)?.toInt() ?? 0,
        maxHeight: (map['maxHeight'] as num?)?.toInt() ?? 0,
        zoomRatio: (map['zoomRatio'] as num?)?.toDouble() ?? 1.0,
      );

  final String id;
  final LensKind kind;
  final LensFacing facing;

  /// Largest still-image size supported by this lens, in pixels.
  final int maxWidth;
  final int maxHeight;

  /// Zoom ratio relative to the main lens (0.5 for ultra-wide, 2 for tele).
  final double zoomRatio;

  double get megapixels => maxWidth * maxHeight / 1e6;
}

/// Configuration used when creating the preview.
class CameraConfig {
  const CameraConfig({
    this.lensId,
    this.facing = LensFacing.back,
    this.quality = CaptureQuality.max,
    this.enableExtensions = false,
  });

  final String? lensId;
  final LensFacing facing;
  final CaptureQuality quality;

  /// Enables CameraX Extensions (HDR / Night / Auto) when supported.
  final bool enableExtensions;

  Map<String, Object?> toMap() => {
        'lensId': lensId,
        'facing': facing.name,
        'quality': quality.name,
        'enableExtensions': enableExtensions,
      };
}

/// Per-shot options.
class CaptureOptions {
  const CaptureOptions({
    this.quality = CaptureQuality.max,
    this.format = ImageFormat.jpeg,
    this.jpegQuality = 95,
    this.outputDir,
    this.lockedFlash,
  });

  final CaptureQuality quality;
  final ImageFormat format;

  /// JPEG quality 1..100. Clamped to >= 95 for [CaptureQuality.max].
  final int jpegQuality;

  /// Directory for the output file. Native side uses app cache when null.
  final String? outputDir;
  final FlashMode? lockedFlash;

  Map<String, Object?> toMap() => {
        'quality': quality.name,
        'format': format.name,
        'jpegQuality': jpegQuality,
        'outputDir': outputDir,
        'flash': lockedFlash?.name,
      };
}

/// Result of a still capture.
class CaptureResult {
  const CaptureResult({
    required this.path,
    required this.width,
    required this.height,
    this.format = ImageFormat.jpeg,
    this.fileSizeBytes = 0,
    this.durationMs = 0,
  });

  factory CaptureResult.fromMap(Map<Object?, Object?> map) => CaptureResult(
        path: map['path']! as String,
        width: (map['width'] as num?)?.toInt() ?? 0,
        height: (map['height'] as num?)?.toInt() ?? 0,
        // Videos report "mp4"; the still-image enum has no entry for it.
        format: ImageFormat.values.asNameMap()[map['format'] as String? ?? 'jpeg'] ?? ImageFormat.jpeg,
        fileSizeBytes: (map['size'] as num?)?.toInt() ?? 0,
        durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      );

  final String path;
  final int width;
  final int height;
  final ImageFormat format;
  final int fileSizeBytes;

  /// Length in milliseconds; 0 for still images.
  final int durationMs;
}

/// Everything the native side needs to burn a watermark into a video.
class VideoWatermarkRequest {
  const VideoWatermarkRequest({
    required this.inputPath,
    required this.outputPath,
    required this.frames,
    this.fontScale = 0.028,
    this.textColor = 0xFFFFFFFF,
    this.backgroundColor = 0,
    this.opacity = 1.0,
    this.position = 'bottomLeft',
    this.align = 'left',
    this.bold = false,
    this.logoPath,
    this.font = 'sans',
    this.marginScale = 1.0,
    this.logoPlacement = 'withText',
    this.logoSize = 0.12,
    this.logoOpacity = 1.0,
  });

  final String inputPath;
  final String outputPath;

  /// Watermark lines for each second of the video (index = second), so a
  /// running clock can be burned in.
  final List<List<String>> frames;
  final double fontScale;
  final int textColor;
  final int backgroundColor;
  final double opacity;
  final String position;
  final String align;
  final bool bold;
  final String? logoPath;
  final String font;
  final double marginScale;

  /// withText, topLeft, topRight, bottomLeft, bottomRight, center or tiled.
  final String logoPlacement;

  /// Logo width as a fraction of image width (ignored for withText).
  final double logoSize;
  final double logoOpacity;

  Map<String, Object?> toMap() => {
        'inputPath': inputPath,
        'outputPath': outputPath,
        'frames': frames,
        'fontScale': fontScale,
        'textColor': textColor,
        'backgroundColor': backgroundColor,
        'opacity': opacity,
        'position': position,
        'align': align,
        'bold': bold,
        'logoPath': logoPath,
        'font': font,
        'marginScale': marginScale,
        'logoPlacement': logoPlacement,
        'logoSize': logoSize,
        'logoOpacity': logoOpacity,
      };
}

/// Live camera state pushed from the native side.
class CameraState {
  const CameraState({
    this.isReady = false,
    this.zoom = 1.0,
    this.minZoom = 1.0,
    this.maxZoom = 1.0,
    this.flash = FlashMode.off,
    this.activeLensId,
    this.error,
    this.textureId,
    this.previewWidth = 0,
    this.previewHeight = 0,
    this.rotationDegrees = 0,
    this.frameAspect = 0,
    this.mirrored = false,
    this.minEv = 0,
    this.maxEv = 0,
    this.extensionActive = false,
  });

  factory CameraState.fromMap(Map<Object?, Object?> map) => CameraState(
        isReady: (map['isReady'] as bool?) ?? false,
        zoom: (map['zoom'] as num?)?.toDouble() ?? 1.0,
        minZoom: (map['minZoom'] as num?)?.toDouble() ?? 1.0,
        maxZoom: (map['maxZoom'] as num?)?.toDouble() ?? 1.0,
        flash: FlashMode.values.byName((map['flash'] as String?) ?? 'off'),
        activeLensId: map['activeLensId'] as String?,
        error: map['error'] as String?,
        textureId: (map['textureId'] as num?)?.toInt(),
        previewWidth: (map['previewWidth'] as num?)?.toInt() ?? 0,
        previewHeight: (map['previewHeight'] as num?)?.toInt() ?? 0,
        rotationDegrees: (map['rotationDegrees'] as num?)?.toInt() ?? 0,
        frameAspect: (map['frameAspect'] as num?)?.toDouble() ?? 0,
        mirrored: (map['mirrored'] as bool?) ?? false,
        minEv: (map['minEv'] as num?)?.toDouble() ?? 0,
        maxEv: (map['maxEv'] as num?)?.toDouble() ?? 0,
        extensionActive: (map['extensionActive'] as bool?) ?? false,
      );

  final bool isReady;
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final FlashMode flash;
  final String? activeLensId;
  final String? error;
  final int? textureId;
  final int previewWidth;
  final int previewHeight;

  /// Clockwise rotation to apply to the texture so it appears upright.
  final int rotationDegrees;

  /// Width/height of the frame region saved photos/videos currently use
  /// (Android; 0 when the platform does not report it).
  final double frameAspect;

  /// True for front cameras: flip horizontally after rotating.
  final bool mirrored;
  final double minEv;
  final double maxEv;
  final bool extensionActive;
}

/// One line of watermark text, already formatted by Dart.
class WatermarkLine {
  const WatermarkLine(this.text);
  final String text;
}

/// Everything the native renderer needs to stamp a photo.
class WatermarkRequest {
  const WatermarkRequest({
    required this.inputPath,
    required this.outputPath,
    required this.lines,
    this.fontScale = 0.028,
    this.textColor = 0xFFFFFFFF,
    this.backgroundColor = 0x99000000,
    this.opacity = 1.0,
    this.position = 'bottomLeft',
    this.align = 'left',
    this.bold = false,
    this.jpegQuality = 95,
    this.latitude,
    this.longitude,
    this.altitude,
    this.timestampMillis,
    this.logoPath,
    this.font = 'sans',
    this.marginScale = 1.0,
    this.logoPlacement = 'withText',
    this.logoSize = 0.12,
    this.logoOpacity = 1.0,
    this.minimapPath,
    this.minimapPlacement = 'topRight',
    this.minimapSize = 0.22,
  });

  final String inputPath;
  final String outputPath;
  final List<String> lines;

  /// Font height as a fraction of image width, so results look identical at
  /// every resolution.
  final double fontScale;
  final int textColor;
  final int backgroundColor;
  final double opacity;

  /// topLeft, topRight, bottomLeft, bottomRight, bottomCenter.
  final String position;
  final String align;
  final bool bold;
  final int jpegQuality;

  /// Optional mini-map PNG stamped in a corner: topLeft, topRight, bottomLeft or bottomRight.
  final String? minimapPath;
  final String minimapPlacement;

  /// Mini-map width as a fraction of image width.
  final double minimapSize;
  final double? latitude;
  final double? longitude;
  final double? altitude;
  final int? timestampMillis;

  /// Optional logo drawn above the text (PNG/JPEG path).
  final String? logoPath;

  /// sans, serif, mono, condensed, rounded or handwriting.
  final String font;
  final double marginScale;

  /// withText, topLeft, topRight, bottomLeft, bottomRight, center or tiled.
  final String logoPlacement;

  /// Logo width as a fraction of image width (ignored for withText).
  final double logoSize;
  final double logoOpacity;

  Map<String, Object?> toMap() => {
        'inputPath': inputPath,
        'outputPath': outputPath,
        'lines': lines,
        'fontScale': fontScale,
        'textColor': textColor,
        'backgroundColor': backgroundColor,
        'opacity': opacity,
        'position': position,
        'align': align,
        'bold': bold,
        'jpegQuality': jpegQuality,
        'minimapPath': minimapPath,
        'minimapPlacement': minimapPlacement,
        'minimapSize': minimapSize,
        'latitude': latitude,
        'longitude': longitude,
        'altitude': altitude,
        'timestampMillis': timestampMillis,
        'logoPath': logoPath,
        'font': font,
        'marginScale': marginScale,
        'logoPlacement': logoPlacement,
        'logoSize': logoSize,
        'logoOpacity': logoOpacity,
      };
}

/// Thrown by the plugin for platform failures.
class NativeCameraException implements Exception {
  const NativeCameraException(this.code, [this.message]);
  final String code;
  final String? message;

  @override
  String toString() => 'NativeCameraException($code, $message)';
}
