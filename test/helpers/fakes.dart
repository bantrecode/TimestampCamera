import 'dart:async';
import 'dart:io';

import 'package:timestamp_camera/core/result/result.dart';
import 'package:timestamp_camera/features/camera/domain/entities/camera_entities.dart';
import 'package:timestamp_camera/features/camera/domain/repositories/camera_repository.dart';
import 'package:timestamp_camera/features/camera/domain/repositories/support_repositories.dart';
import 'package:timestamp_camera/features/camera/domain/usecases/score_sharpness.dart';
import 'package:timestamp_camera/features/gallery/domain/entities/photo_record.dart';
import 'package:timestamp_camera/features/gallery/domain/repositories/gallery_repository.dart';
import 'package:timestamp_camera/features/location/domain/entities/location_info.dart';
import 'package:timestamp_camera/features/location/domain/repositories/location_repository.dart';
import 'package:timestamp_camera/features/settings/domain/entities/app_settings.dart';

class FakeCamera implements CameraRepository {
  FakeCamera(this.dir);
  final Directory dir;
  int shots = 0;
  final stamped = <StampRequest>[];
  Failure? captureFailure;

  @override
  Future<Result<CapturedFrame>> capture({required PhotoQuality quality, required PhotoFormat format}) async {
    if (captureFailure != null) return Err(captureFailure!);
    final f = File('${dir.path}/shot_${shots++}.jpg')..writeAsBytesSync([1, 2, 3]);
    return Ok(CapturedFrame(path: f.path, width: 4000, height: 3000, sizeBytes: 3));
  }

  @override
  Future<Result<CapturedFrame>> stamp(StampRequest r) async {
    stamped.add(r);
    File(r.outputPath).writeAsBytesSync([9, 9]);
    return Ok(CapturedFrame(path: r.outputPath, width: 4000, height: 3000, sizeBytes: 2));
  }

  @override
  Future<Result<List<LensOption>>> lenses() async => const Ok([]);
  @override
  Future<Result<void>> start({String? lensId, required PhotoQuality quality, required bool extensions}) async => const Ok(null);
  @override
  Future<Result<void>> setLens(String lensId) async => const Ok(null);
  @override
  Future<void> setFlash(FlashSetting mode) async {}
  @override
  Future<void> setZoom(double zoom) async {}
  @override
  Future<void> focusAt(double x, double y) async {}
  @override
  Future<void> lockFocus(bool locked) async {}
  @override
  Future<void> setExposure(double ev) async {}
  @override
  Future<void> stop() async {}
  @override
  Stream<CameraStatus> get status => const Stream.empty();

  // ---- Video ----
  final videoStamped = <VideoStampRequest>[];
  Failure? stampVideoFailure;
  int videoDurationMs = 3200;
  CaptureMode mode = CaptureMode.photo;
  bool recording = false;

  @override
  Future<Result<void>> setMode(CaptureMode m) async {
    mode = m;
    return const Ok(null);
  }

  @override
  Future<Result<void>> setAspect(int width, int height) async => const Ok(null);

  @override
  Future<Result<void>> startRecording({required bool audio}) async {
    recording = true;
    return const Ok(null);
  }

  @override
  Future<Result<VideoClip>> stopRecording() async {
    recording = false;
    final f = File('${dir.path}/vid_${shots++}.mp4')..writeAsBytesSync([1, 2, 3]);
    return Ok(VideoClip(path: f.path, width: 1920, height: 1080, sizeBytes: 3, durationMs: videoDurationMs));
  }

  @override
  Future<Result<VideoClip>> stampVideo(VideoStampRequest r) async {
    videoStamped.add(r);
    if (stampVideoFailure != null) return Err(stampVideoFailure!);
    File(r.outputPath).writeAsBytesSync([9, 9]);
    return Ok(VideoClip(path: r.outputPath, width: 1920, height: 1080, sizeBytes: 2, durationMs: videoDurationMs));
  }

  @override
  Future<Result<String>> videoThumbnail(String videoPath, String outputPath) async {
    File(outputPath).writeAsBytesSync([7]);
    return Ok(outputPath);
  }
}

class FakeStability implements StabilityRepository {
  int waits = 0;
  @override
  Stream<double> get motion => const Stream.empty();
  @override
  bool get isSteady => true;
  @override
  Future<bool> waitUntilSteady(Duration maxWait) async {
    waits++;
    return true;
  }
}

class FakeLight implements LightMeter {
  FakeLight(this.low);
  final bool low;
  @override
  Future<bool> isLowLight(String path) async => low;
}

/// Scores by file name order given in [scores] (index = shot number).
class FakeScorer implements SharpnessScorer {
  FakeScorer(this.scores);
  final List<double> scores;
  @override
  Future<double> score(String path) async {
    final m = RegExp(r'shot_(\d+)').firstMatch(path);
    if (m == null) return 1000;
    return scores[int.parse(m.group(1)!)];
  }
}

class FakeStorage implements PhotoStorage {
  FakeStorage(this.dir);
  final Directory dir;
  final deleted = <String>[];
  int _n = 0;

  @override
  Future<String> newPhotoPath({String suffix = '', String ext = 'jpg'}) async => '${dir.path}/out_${_n++}$suffix.$ext';
  @override
  Future<void> deleteFile(String path) async {
    deleted.add(path);
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  }

  @override
  Future<void> copyFile(String from, String to) async => File(from).copySync(to);

  @override
  Future<String> pathForName(String baseName, {String ext = "jpg"}) async => "${dir.path}/$baseName.$ext";

  @override
  Future<String> rename(String path, String newBaseName) async {
    final target = "${File(path).parent.path}/$newBaseName.jpg";
    File(path).renameSync(target);
    return target;
  }
}

class FakePhotos implements PhotoRepository {
  final items = <PhotoRecord>[];
  @override
  Stream<List<PhotoRecord>> watchAll() => Stream.value(items);
  @override
  Future<PhotoRecord> insert(PhotoRecord r) async {
    items.add(r);
    return r;
  }

  @override
  Future<void> delete(PhotoRecord r) async => items.remove(r);

  @override
  Future<PhotoRecord> updatePath(PhotoRecord r, String newPath) async => r;
}

class FakeLocation implements LocationRepository {
  FakeLocation(this.result);
  final LocationResult result;
  @override
  LocationInfo? get cached => result.info;
  @override
  Future<LocationResult> current({Duration timeout = const Duration(seconds: 3)}) async => result;
  @override
  Stream<LocationResult> watch() => const Stream.empty();
}

class FakeAddress implements AddressRepository {
  FakeAddress(this.address);
  final String? address;
  @override
  Future<String?> addressFor(double latitude, double longitude) async => address;
}

class FakeHeading implements HeadingRepository {
  @override
  Stream<double> get headings => const Stream.empty();
}
