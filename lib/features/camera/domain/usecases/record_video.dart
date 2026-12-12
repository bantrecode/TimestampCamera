import '../../../../core/result/result.dart';
import '../../../../core/utils/file_names.dart';
import '../../../gallery/domain/entities/photo_record.dart';
import '../../../gallery/domain/repositories/gallery_repository.dart';
import '../../../location/domain/entities/location_info.dart';
import '../../../location/domain/repositories/location_repository.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../watermark/domain/entities/watermark_config.dart';
import '../../../watermark/domain/usecases/build_watermark_lines.dart';
import '../entities/camera_entities.dart';
import '../repositories/camera_repository.dart';
import '../repositories/support_repositories.dart';

/// Video pipeline: start recording -> stop -> burn watermark (running clock)
/// -> thumbnail -> index in the database.
class RecordVideo {
  const RecordVideo({
    required this.camera,
    required this.storage,
    required this.photos,
    required this.location,
    required this.address,
  });

  final CameraRepository camera;
  final PhotoStorage storage;
  final PhotoRepository photos;
  final LocationRepository location;
  final AddressRepository address;

  Future<Result<void>> start({required bool audio}) => camera.startRecording(audio: audio);

  /// Looks the position up while the clip is being recorded.
  Future<LocationResult> locate() => location.current(timeout: const Duration(seconds: 2));

  Future<Result<PhotoRecord>> finish({
    required DateTime startedAt,
    required Future<LocationResult> locating,
    required AppSettings settings,
    required WatermarkConfig watermark,
    required String noLocationText,
    String? locale,
    double? heading,
    int index = 1,
  }) async {
    final stopped = await camera.stopRecording();
    final raw = stopped.valueOrNull;
    if (raw == null) return Err(stopped.failureOrNull!);

    final loc = (await locating).info;
    String? addr;
    if (loc != null) addr = await address.addressFor(loc.latitude, loc.longitude);

    final baseName = FileNames.build(prefix: settings.filePrefix, mode: settings.fileNameMode, time: startedAt, index: index);
    final target = await storage.pathForName(baseName, ext: 'mp4');

    var clip = raw;
    if (settings.watermarkEnabled) {
      final seconds = (raw.durationMs / 1000).ceil().clamp(1, 24 * 3600);
      final frames = <List<String>>[
        for (var i = 0; i < seconds; i++)
          BuildWatermarkLines.build(
            watermark,
            WatermarkData(
              time: startedAt.add(Duration(seconds: i)),
              location: loc,
              address: addr,
              headingDegrees: heading,
              index: index,
              noLocationText: noLocationText,
              locale: locale,
            ),
          ),
      ];
      final stamped = await camera.stampVideo(VideoStampRequest(
        inputPath: raw.path,
        outputPath: target,
        frames: frames,
        fontScale: watermark.fontScale,
        textColor: watermark.textColor,
        opacity: watermark.opacity,
        position: watermark.position.name,
        align: watermark.align.name,
        bold: watermark.bold,
        logoPath: watermark.logoPath.isEmpty ? null : watermark.logoPath,
        font: watermark.font.name,
        marginScale: watermark.marginScale,
        logoPlacement: watermark.logoPlacement.name,
        logoSize: watermark.logoSize,
        logoOpacity: watermark.logoOpacity,
      ));
      final out = stamped.valueOrNull;
      if (out == null) {
        await storage.deleteFile(raw.path);
        return Err(stamped.failureOrNull!);
      }
      clip = out;
      await storage.deleteFile(raw.path);
    } else {
      await storage.copyFile(raw.path, target);
      await storage.deleteFile(raw.path);
      clip = VideoClip(path: target, width: raw.width, height: raw.height, sizeBytes: raw.sizeBytes, durationMs: raw.durationMs);
    }

    final thumbPath = await storage.pathForName('${baseName}_thumb', ext: 'jpg');
    final thumb = (await camera.videoThumbnail(clip.path, thumbPath)).valueOrNull;

    final record = await photos.insert(PhotoRecord(
      path: clip.path,
      takenAt: startedAt,
      latitude: loc?.latitude,
      longitude: loc?.longitude,
      accuracyMeters: loc?.accuracyMeters,
      address: addr,
      isMockLocation: loc?.isMock ?? false,
      width: clip.width,
      height: clip.height,
      sizeBytes: clip.sizeBytes,
      isVideo: true,
      durationMs: clip.durationMs,
      thumbPath: thumb,
    ));
    return Ok(record);
  }
}
