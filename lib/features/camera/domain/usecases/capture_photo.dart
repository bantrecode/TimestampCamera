import '../../../../core/constants/quality_thresholds.dart';
import '../../../../core/result/result.dart';
import '../../../../core/utils/file_names.dart';
import '../../../../core/utils/file_hash.dart';
import '../../../gallery/domain/entities/photo_record.dart';
import '../../../gallery/domain/repositories/gallery_repository.dart';
import '../../../location/domain/entities/location_info.dart';
import '../../../location/domain/repositories/location_repository.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../watermark/domain/entities/watermark_config.dart';
import '../../../watermark/domain/usecases/apply_watermark.dart';
import '../../../watermark/domain/usecases/build_watermark_lines.dart';
import '../entities/camera_entities.dart';
import '../repositories/camera_repository.dart';
import '../repositories/support_repositories.dart';
import 'score_sharpness.dart';

class CaptureOutcome {
  const CaptureOutcome({required this.record, required this.blurry, required this.lowLight, required this.hasLocation});
  final PhotoRecord record;
  final bool blurry;
  final bool lowLight;
  final bool hasLocation;
}

/// Whole shooting pipeline: steady-wait -> capture (burst) -> pick sharpest ->
/// watermark on the full-res file -> index in the database.
class CapturePhoto {
  const CapturePhoto({
    required this.camera,
    required this.stability,
    required this.lightMeter,
    required this.scoreSharpness,
    required this.applyWatermark,
    required this.storage,
    required this.photos,
    required this.location,
    required this.address,
    required this.headings,
    this.clock = DateTime.now,
  });

  final CameraRepository camera;
  final StabilityRepository stability;
  final LightMeter lightMeter;
  final ScoreSharpness scoreSharpness;
  final ApplyWatermark applyWatermark;
  final PhotoStorage storage;
  final PhotoRepository photos;
  final LocationRepository location;
  final AddressRepository address;
  final HeadingRepository headings;

  /// Time source (device time, or NTP-corrected).
  final DateTime Function() clock;

  Future<Result<CaptureOutcome>> call({
    required AppSettings settings,
    required WatermarkConfig watermark,
    required String noLocationText,
    String? locale,
    double? heading,
    int index = 1,
  }) async {
    if (settings.captureWhenSteady) {
      await stability.waitUntilSteady(QualityThresholds.maxStabilityWait);
    }
    final shotTime = clock();
    // Location lookup runs while the sensor exposes; it never blocks capture
    // for more than a short timeout.
    final locFuture = location.current(timeout: const Duration(seconds: 2));

    final first = await camera.capture(quality: settings.quality, format: settings.format);
    final firstFrame = first.valueOrNull;
    if (firstFrame == null) return Err(first.failureOrNull!);

    final lowLight = await lightMeter.isLowLight(firstFrame.path);
    final wantsBurst = settings.burst == BurstMode.on || (settings.burst == BurstMode.auto && lowLight);

    var best = firstFrame;
    var bestScore = await scoreSharpness(firstFrame.path);
    if (wantsBurst) {
      final extras = <CapturedFrame>[];
      for (var i = 1; i < QualityThresholds.burstFrames; i++) {
        final r = await camera.capture(quality: settings.quality, format: settings.format);
        final f = r.valueOrNull;
        if (f != null) extras.add(f);
      }
      for (final f in extras) {
        final s = await scoreSharpness(f.path);
        if (s > bestScore) {
          await storage.deleteFile(best.path);
          best = f;
          bestScore = s;
        } else {
          await storage.deleteFile(f.path);
        }
      }
    }

    final digest = await FileHash.sha256Of(best.path);

    final locResult = await locFuture;
    final loc = locResult.info;
    String? addr;
    if (loc != null) addr = await address.addressFor(loc.latitude, loc.longitude);

    final data = WatermarkData(
      time: shotTime,
      location: loc,
      address: addr,
      headingDegrees: heading,
      index: index,
      noLocationText: noLocationText,
      locale: locale,
    );

    final baseName = FileNames.build(
      prefix: settings.filePrefix,
      mode: settings.fileNameMode,
      time: shotTime,
      index: index,
    );
    final ext = best.path.toLowerCase().endsWith(".heic") ? "heic" : "jpg";
    final targetPath = await storage.pathForName(baseName, ext: settings.watermarkEnabled ? "jpg" : ext);
    var finalPath = best.path;
    var original = settings.saveOriginal ? best.path : null;
    var frame = best;
    if (settings.watermarkEnabled) {
      final stamped = await applyWatermark(inputPath: best.path, config: watermark, data: data, outputPath: targetPath);
      final out = stamped.valueOrNull;
      if (out == null) return Err(stamped.failureOrNull!);
      frame = out;
      finalPath = out.path;
      if (!settings.saveOriginal) await storage.deleteFile(best.path);
    } else {
      original = null;
      finalPath = await _copyTo(best.path, targetPath, storage);
    }
    // Move non-stamped original into app storage so it survives cache cleanup.
    if (original != null) {
      final keep = await storage.pathForName('${baseName}_original', ext: ext);
      original = await _copyTo(original, keep, storage);
    }

    final record = await photos.insert(PhotoRecord(
      path: finalPath,
      originalPath: original,
      takenAt: shotTime,
      latitude: loc?.latitude,
      longitude: loc?.longitude,
      accuracyMeters: loc?.accuracyMeters,
      address: addr,
      isMockLocation: loc?.isMock ?? false,
      width: frame.width,
      height: frame.height,
      sizeBytes: frame.sizeBytes,
      sharpness: bestScore,
      sha256: digest,
      note: watermark.note,
    ));
    return Ok(CaptureOutcome(
      record: record,
      blurry: ScoreSharpness.isBlurry(bestScore),
      lowLight: lowLight,
      hasLocation: locResult.status == LocationStatus.ok && loc != null,
    ));
  }

  Future<String> _copyTo(String from, String to, PhotoStorage storage) async {
    await storage.copyFile(from, to);
    if (from != to) await storage.deleteFile(from);
    return to;
  }
}
