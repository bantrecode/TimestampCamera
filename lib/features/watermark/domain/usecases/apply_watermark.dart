import '../../../../core/result/result.dart';
import '../../../camera/domain/entities/camera_entities.dart';
import '../../../camera/domain/repositories/camera_repository.dart';
import '../../../camera/domain/repositories/support_repositories.dart';
import '../entities/watermark_config.dart';
import 'build_watermark_lines.dart';

/// Stamps the full-resolution file natively; returns the new file.
class ApplyWatermark {
  const ApplyWatermark(this._camera, this._storage);
  final CameraRepository _camera;
  final PhotoStorage _storage;

  Future<Result<CapturedFrame>> call({
    required String inputPath,
    required WatermarkConfig config,
    required WatermarkData data,
  }) async {
    final out = await _storage.newPhotoPath();
    final loc = data.location;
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
    ));
  }
}
