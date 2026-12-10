import 'package:flutter/material.dart';

import '../../domain/entities/camera_entities.dart';

/// Shows the native texture upright and (for the front camera) mirrored.
class CameraPreviewTexture extends StatelessWidget {
  const CameraPreviewTexture({super.key, required this.status, required this.child});

  final CameraStatus status;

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
    return AspectRatio(
      aspectRatio: aspectOf(status),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.flip(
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
          child,
        ],
      ),
    );
  }
}
