import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timestamp_camera/core/constants/quality_thresholds.dart';
import 'package:timestamp_camera/core/result/result.dart';
import 'package:timestamp_camera/features/camera/domain/usecases/capture_photo.dart';
import 'package:timestamp_camera/features/camera/domain/usecases/score_sharpness.dart';
import 'package:timestamp_camera/features/location/domain/entities/location_info.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';
import 'package:timestamp_camera/features/watermark/domain/usecases/apply_watermark.dart';

import 'helpers/fakes.dart';

void main() {
  setUpAll(initializeDateFormatting);

  late Directory dir;
  late FakeCamera camera;
  late FakeStability stability;
  late FakeStorage storage;
  late FakePhotos photos;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('capture_test');
    camera = FakeCamera(dir);
    stability = FakeStability();
    storage = FakeStorage(dir);
    photos = FakePhotos();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  CapturePhoto build({
    bool lowLight = false,
    List<double> scores = const [500, 500, 500],
    LocationResult? location,
    String? address = '1 Test St',
  }) =>
      CapturePhoto(
        camera: camera,
        stability: stability,
        lightMeter: FakeLight(lowLight),
        scoreSharpness: ScoreSharpness(FakeScorer(scores)),
        applyWatermark: ApplyWatermark(camera),
        storage: storage,
        photos: photos,
        location: FakeLocation(location ??
            const LocationResult(LocationStatus.ok, LocationInfo(latitude: 10.5, longitude: 106.5, accuracyMeters: 5))),
        address: FakeAddress(address),
        headings: FakeHeading(),
      );

  Future<Result<CaptureOutcome>> run(CapturePhoto uc, {AppSettings settings = const AppSettings()}) => uc(
        settings: settings,
        watermark: const WatermarkConfig(),
        noLocationText: 'No location',
        locale: 'en',
      );

  test('single shot: stamps natively, indexes, removes the raw file', () async {
    final r = await run(build(), settings: const AppSettings(burst: BurstMode.off));
    final out = r.valueOrNull!;
    expect(camera.shots, 1);
    expect(camera.stamped.single.lines.any((l) => l.contains('10.500000')), isTrue);
    expect(camera.stamped.single.lines, contains('1 Test St'));
    expect(photos.items.single.path, out.record.path);
    expect(File(out.record.path).existsSync(), isTrue);
    expect(File('${dir.path}/shot_0.jpg').existsSync(), isFalse);
    expect(out.hasLocation, isTrue);
  });

  test('quick note is stored on the record (DB and PDF read it)', () async {
    final r = await build()(
      settings: const AppSettings(burst: BurstMode.off),
      watermark: const WatermarkConfig(note: 'Gate 3'),
      noLocationText: 'No location',
      locale: 'en',
    );
    expect(r.valueOrNull!.record.note, 'Gate 3');
    expect(photos.items.single.note, 'Gate 3');
  });

  test('burst keeps only the sharpest frame', () async {
    final r = await run(build(scores: [40, 300, 120]), settings: const AppSettings(burst: BurstMode.on));
    expect(r.isOk, isTrue);
    expect(camera.shots, QualityThresholds.burstFrames);
    expect(camera.stamped.single.inputPath, endsWith('shot_1.jpg'));
    expect(File('${dir.path}/shot_0.jpg').existsSync(), isFalse);
    expect(File('${dir.path}/shot_2.jpg').existsSync(), isFalse);
  });

  test('auto burst triggers only in low light', () async {
    await run(build(lowLight: false));
    expect(camera.shots, 1);
    camera.shots = 0;
    await run(build(lowLight: true));
    expect(camera.shots, QualityThresholds.burstFrames);
  });

  test('blurry result is flagged', () async {
    final r = await run(build(scores: [5]), settings: const AppSettings(burst: BurstMode.off));
    expect(r.valueOrNull!.blurry, isTrue);
    expect(photos.items.single.sharpness, 5);
  });

  test('no location still captures and shows the fallback text', () async {
    final r = await run(
      build(location: const LocationResult(LocationStatus.permissionDenied), address: null),
      settings: const AppSettings(burst: BurstMode.off),
    );
    expect(r.isOk, isTrue);
    expect(r.valueOrNull!.hasLocation, isFalse);
    expect(camera.stamped.single.lines, contains('No location'));
    expect(photos.items.single.latitude, isNull);
  });

  test('capture when steady waits for stability first', () async {
    await run(build(), settings: const AppSettings(captureWhenSteady: true, burst: BurstMode.off));
    expect(stability.waits, 1);
  });

  test('watermark off stores the plain photo in app storage', () async {
    final r = await run(build(), settings: const AppSettings(watermarkEnabled: false, burst: BurstMode.off));
    expect(camera.stamped, isEmpty);
    expect(r.valueOrNull!.record.path, contains('TS_'));
    expect(r.valueOrNull!.record.path, endsWith('_001.jpg'));
  });

  test('save original keeps an unstamped copy', () async {
    final r = await run(build(), settings: const AppSettings(saveOriginal: true, burst: BurstMode.off));
    final rec = r.valueOrNull!.record;
    expect(rec.originalPath, isNotNull);
    expect(File(rec.originalPath!).existsSync(), isTrue);
  });

  test('camera failure is returned, nothing indexed', () async {
    camera.captureFailure = const Failure(FailureCode.cameraBusy);
    final r = await run(build());
    expect(r.failureOrNull!.code, FailureCode.cameraBusy);
    expect(photos.items, isEmpty);
  });
}
