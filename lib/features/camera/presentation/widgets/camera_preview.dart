import 'package:flutter/material.dart';

import '../../domain/entities/camera_entities.dart';

/// Shows the native texture upright and (for the front camera) mirrored.
class CameraPreviewTexture extends StatelessWidget {
  const CameraPreviewTexture({super.key, required this.status, required this.child, this.cropAspect});

  final CameraStatus status;

  /// Width/height of the visible (center-cropped) frame; null shows the full frame.
  final double? cropAspect;

  /// Painted on top of the preview, sharing its exact bounds.
  final Widget child;

  /// Display aspect ratio (width / height) after rotation.
  static double aspectOf(CameraStatus s) {
    if (s.previewWidth == 0 || s.previewHeight == 0) return 3 / 4;
    final quarter = (s.rotationDegrees ~/ 90) % 4;
    return quarter.isOdd ? s.previewHeight / s.previewWidth : s.previewWidth / s.previewHeight;
  }

  @override
  Widget build(BuildContext context) {
    final id = status.textureId;
    if (id == null || status.previewWidth == 0) return const SizedBox.shrink();
    final quarter = (status.rotationDegrees ~/ 90) % 4;
    final full = aspectOf(status);
    return AspectRatio(
      aspectRatio: cropAspect ?? full,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The full sensor frame, center-cropped to the chosen ratio (same
          // crop CameraX applies to the saved photo/video).
          ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: full * 1000,
                height: 1000,
                child: Transform.flip(
                  flipX: status.mirrored,
                  child: FittedBox(
                    fit: BoxFit.fill,
                    child: RotatedBox(
                      quarterTurns: quarter,
                      child: SizedBox(
                        width: status.previewWidth.toDouble(),
                        height: status.previewHeight.toDouble(),
                        child: RepaintBoundary(child: Texture(textureId: id)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
