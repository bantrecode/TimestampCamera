import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timestamp_camera/core/result/result.dart';
import 'package:timestamp_camera/features/camera/domain/usecases/record_video.dart';
import 'package:timestamp_camera/features/location/domain/entities/location_info.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';
import 'package:timestamp_camera/features/watermark/domain/entities/watermark_config.dart';

import 'helpers/fakes.dart';

void main() {
  setUpAll(initializeDateFormatting);

  late Directory dir;
  late FakeCamera camera;
  late FakeStorage storage;
  late FakePhotos photos;
  final started = DateTime(2026, 12, 10, 21, 30, 0);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('record_test');
    camera = FakeCamera(dir);
    storage = FakeStorage(dir);
    photos = FakePhotos();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  RecordVideo build() => RecordVideo(
        camera: camera,
        storage: storage,
        photos: photos,
        location: FakeLocation(const LocationResult(LocationStatus.ok, LocationInfo(latitude: 10.5, longitude: 106.5, accuracyMeters: 5))),
        address: FakeAddress('1 Test St'),
      );

  Future<Result<dynamic>> finish(RecordVideo uc, AppSettings settings) => uc.finish(
        startedAt: started,
        locating: uc.locate(),
        settings: settings,
        watermark: const WatermarkConfig(),
        noLocationText: 'No location',
        locale: 'en',
      );

  test('burns one set of lines per second, with the clock advancing', () async {
    camera.videoDurationMs = 3200; // 4 seconds incl. the partial one
    final r = await finish(build(), const AppSettings());
    expect(r.isOk, isTrue);

    final req = camera.videoStamped.single;
    expect(req.frames.length, 4);
    expect(req.frames[0].join('|'), isNot(equals(req.frames[1].join('|'))));
    expect(req.frames[0].join('|'), contains('21:30:00'));
    expect(req.frames[3].join('|'), contains('21:30:03'));
  });

  test('stores a video record with duration, thumbnail and location', () async {
    final r = await finish(build(), const AppSettings());
    final rec = (r as Ok).value;
    expect(rec.isVideo, isTrue);
    expect(rec.durationMs, 3200);
    expect(rec.thumbPath, isNotNull);
    expect(rec.path, endsWith('.mp4'));
    expect(rec.latitude, 10.5);
    expect(photos.items.length, 1);
  });

  test('raw recording is removed after the watermark is burned in', () async {
    await finish(build(), const AppSettings());
    final raw = Directory(dir.path).listSync().where((f) => f.path.contains('vid_'));
    expect(raw, isEmpty);
  });

  test('watermark disabled: clip is moved, nothing is stamped', () async {
    final r = await finish(build(), const AppSettings(watermarkEnabled: false));
    expect(r.isOk, isTrue);
    expect(camera.videoStamped, isEmpty);
    expect(File((r as Ok).value.path as String).existsSync(), isTrue);
  });

  test('watermark failure surfaces the error and stores nothing', () async {
    camera.stampVideoFailure = const Failure(FailureCode.watermarkFailed);
    final r = await finish(build(), const AppSettings());
    expect(r.failureOrNull?.code, FailureCode.watermarkFailed);
    expect(photos.items, isEmpty);
  });
}
