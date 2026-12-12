import '../../../../core/result/result.dart';
import '../../../camera/domain/entities/camera_entities.dart';
import '../../../camera/domain/repositories/camera_repository.dart';
import '../entities/watermark_config.dart';
import '../repositories/minimap_repository.dart';
import 'build_watermark_lines.dart';

/// Stamps the full-resolution file natively; returns the new file.
class ApplyWatermark {
  const ApplyWatermark(this._camera, [this._minimap]);
  final CameraRepository _camera;
  final MinimapRepository? _minimap;

  Future<Result<CapturedFrame>> call({
    required String inputPath,
    required WatermarkConfig config,
    required WatermarkData data,
    required String outputPath,
  }) async {
    final out = outputPath;
    final loc = data.location;
    // Cache-only render: never touches the network while capturing.
    final map = (config.minimap && loc != null && _minimap != null) ? await _minimap.render(loc) : null;
    return _camera.stamp(StampRequest(
      inputPath: inputPath,
      outputPath: out,
      lines: BuildWatermarkLines.build(config, data),
      fontScale: config.fontScale,
      textColor: config.textColor,
      backgroundColor: config.backgroundColor,
      opacity: config.opacity,
      position: config.position.name,
      align: config.align.name,
      bold: config.bold,
      latitude: loc?.latitude,
      longitude: loc?.longitude,
      altitude: loc?.altitude,
      timestampMillis: data.time.millisecondsSinceEpoch,
      logoPath: config.logoPath.isEmpty ? null : config.logoPath,
      font: config.font.name,
      marginScale: config.marginScale,
      logoPlacement: config.logoPlacement.name,
      logoSize: config.logoSize,
      logoOpacity: config.logoOpacity,
      minimapPath: map,
      minimapPlacement: config.minimapPlacement.name,
      minimapSize: config.minimapSize,
    ));
  }
}
