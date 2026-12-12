enum LensType { main, ultraWide, tele, front }

enum FlashSetting { off, auto, on, torch }

class LensOption {
  const LensOption({required this.id, required this.type, required this.zoomRatio, this.maxWidth = 0, this.maxHeight = 0});
  final String id;
  final LensType type;
  final double zoomRatio;
  final int maxWidth;
  final int maxHeight;
}

/// Live camera info shown by the UI.
class CameraStatus {
  const CameraStatus({
    this.ready = false,
    this.textureId,
    this.previewWidth = 0,
    this.previewHeight = 0,
    this.rotationDegrees = 0,
    this.frameAspect = 0,
    this.mirrored = false,
    this.zoom = 1,
    this.minZoom = 1,
    this.maxZoom = 1,
    this.minEv = 0,
    this.maxEv = 0,
    this.activeLensId,
  });

  final bool ready;
  final int? textureId;
  final int previewWidth;
  final int previewHeight;
  final int rotationDegrees;

  /// Width/height of the region photos/videos are saved in right now (0 = unknown).
  final double frameAspect;
  final bool mirrored;
  final double zoom;
  final double minZoom;
  final double maxZoom;
  final double minEv;
  final double maxEv;
  final String? activeLensId;
}

class CapturedFrame {
  const CapturedFrame({required this.path, required this.width, required this.height, this.sizeBytes = 0});
  final String path;
  final int width;
  final int height;
  final int sizeBytes;
}

/// Parameters for the native watermark renderer (domain-level mirror).
class StampRequest {
  const StampRequest({
    required this.inputPath,
    required this.outputPath,
    required this.lines,
    required this.fontScale,
    required this.textColor,
    required this.backgroundColor,
    required this.opacity,
    required this.position,
    required this.align,
    required this.bold,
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
  final double fontScale;
  final int textColor;
  final int backgroundColor;
  final double opacity;
  final String position;
  final String align;
  final bool bold;
  final double? latitude;
  final double? longitude;
  final double? altitude;
  final int? timestampMillis;
  final String? logoPath;
  final String font;
  final double marginScale;
  final String logoPlacement;
  final double logoSize;
  final double logoOpacity;
  final String? minimapPath;
  final String minimapPlacement;
  final double minimapSize;
}

/// What the shutter does: take a still or record a video.
enum CaptureMode { photo, video }

/// A recorded video file (before or after the watermark is burned in).
class VideoClip {
  const VideoClip({required this.path, required this.width, required this.height, this.sizeBytes = 0, this.durationMs = 0});
  final String path;
  final int width;
  final int height;
  final int sizeBytes;
  final int durationMs;
}

/// Parameters for burning the watermark into a video (domain-level mirror).
class VideoStampRequest {
  const VideoStampRequest({
    required this.inputPath,
    required this.outputPath,
    required this.frames,
    required this.fontScale,
    required this.textColor,
    required this.opacity,
    required this.position,
    required this.align,
    required this.bold,
    this.logoPath,
    this.font = 'sans',
    this.marginScale = 1.0,
    this.logoPlacement = 'withText',
    this.logoSize = 0.12,
    this.logoOpacity = 1.0,
  });

  final String inputPath;
  final String outputPath;

  /// Watermark lines for each second of the clip.
  final List<List<String>> frames;
  final double fontScale;
  final int textColor;
  final double opacity;
  final String position;
  final String align;
  final bool bold;
  final String? logoPath;
  final String font;
  final double marginScale;
  final String logoPlacement;
  final double logoSize;
  final double logoOpacity;
}
