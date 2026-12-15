import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/providers.dart';
import '../../../core/result/result.dart';
import '../../gallery/domain/entities/photo_record.dart';
import '../../location/domain/entities/location_info.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../domain/entities/camera_entities.dart';
import '../domain/usecases/capture_photo.dart';

enum CameraPhase { initializing, ready, permissionDenied, error }

class CameraUiState {
  const CameraUiState({
    this.phase = CameraPhase.initializing,
    this.lenses = const [],
    this.status = const CameraStatus(),
    this.flash = FlashSetting.off,
    this.ev = 0,
    this.capturing = false,
    this.focusPoint,
    this.focusLocked = false,
    this.failure,
    this.countdown,
    this.intervalActive = false,
    this.intervalShots = 0,
    this.mode = CaptureMode.photo,
    this.recording = false,
    this.recordSeconds = 0,
    this.processing = false,
  });

  final CaptureMode mode;

  /// A video is being recorded.
  final bool recording;
  final int recordSeconds;

  /// The finished video is being watermarked / saved.
  final bool processing;

  final CameraPhase phase;
  final List<LensOption> lenses;
  final CameraStatus status;
  final FlashSetting flash;
  final double ev;
  final bool capturing;
  final Offset? focusPoint;
  final bool focusLocked;
  final Failure? failure;

  /// Seconds left before the timed shot fires, or null.
  final int? countdown;
  final bool intervalActive;
  final int intervalShots;

  CameraUiState copyWith({
    CameraPhase? phase,
    List<LensOption>? lenses,
    CameraStatus? status,
    FlashSetting? flash,
    double? ev,
    bool? capturing,
    Offset? focusPoint,
    bool clearFocus = false,
    bool? focusLocked,
    Failure? failure,
    bool clearFailure = false,
    int? countdown,
    bool clearCountdown = false,
    bool? intervalActive,
    int? intervalShots,
    CaptureMode? mode,
    bool? recording,
    int? recordSeconds,
    bool? processing,
  }) =>
      CameraUiState(
        mode: mode ?? this.mode,
        recording: recording ?? this.recording,
        recordSeconds: recordSeconds ?? this.recordSeconds,
        processing: processing ?? this.processing,
        phase: phase ?? this.phase,
        lenses: lenses ?? this.lenses,
        status: status ?? this.status,
        flash: flash ?? this.flash,
        ev: ev ?? this.ev,
        capturing: capturing ?? this.capturing,
        focusPoint: clearFocus ? null : (focusPoint ?? this.focusPoint),
        focusLocked: focusLocked ?? this.focusLocked,
        failure: clearFailure ? null : (failure ?? this.failure),
        countdown: clearCountdown ? null : (countdown ?? this.countdown),
        intervalActive: intervalActive ?? this.intervalActive,
        intervalShots: intervalShots ?? this.intervalShots,
      );
}

/// What the review screen needs after a capture.
class CaptureReport {
  const CaptureReport({required this.outcome, required this.saved});
  final CaptureOutcome outcome;
  final bool saved;
}

/// What the review screen needs after a video.
class VideoReport {
  const VideoReport({required this.record, required this.saved});
  final PhotoRecord record;
  final bool saved;
}

class CameraViewModel extends Notifier<CameraUiState> {
  StreamSubscription<CameraStatus>? _sub;
  Timer? _focusTimer;
  Timer? _recordTimer;
  DateTime? _recordStart;
  Future<LocationResult>? _locating;
  String _noLocationText = '';
  String? _locale;

  @override
  CameraUiState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _focusTimer?.cancel();
      _recordTimer?.cancel();
    });
    return const CameraUiState();
  }

  Future<void> start() async {
    state = state.copyWith(phase: CameraPhase.initializing, clearFailure: true);
    final cam = await Permission.camera.status;
    if (!cam.isGranted) {
      state = state.copyWith(phase: CameraPhase.permissionDenied);
      return;
    }
    final repo = ref.read(cameraRepositoryProvider);
    final settings = ref.read(settingsProvider);
    await _sub?.cancel();
    _sub = repo.status.listen((s) => state = state.copyWith(status: s));
    final started = await repo.start(quality: settings.quality, extensions: settings.extensions);
    final failure = started.failureOrNull;
    if (failure != null) {
      state = state.copyWith(phase: CameraPhase.error, failure: failure);
      return;
    }
    // The native side always starts in photo mode; restore the chosen mode.
    if (state.mode == CaptureMode.video) await repo.setMode(CaptureMode.video);
    _appliedAspect = null; // native restarts at 3:4
    await applyAspect(settings.aspect);
    final lenses = await repo.lenses();
    state = state.copyWith(phase: CameraPhase.ready, lenses: lenses.valueOrNull ?? const []);
  }

  Future<void> stop() async {
    // Leaving the screen mid-recording: keep the clip (saved in the background).
    if (state.recording) await _finishRecording();
    await _sub?.cancel();
    _sub = null;
    await ref.read(cameraRepositoryProvider).stop();
  }

  Future<void> cycleFlash() async {
    const order = [FlashSetting.off, FlashSetting.auto, FlashSetting.on, FlashSetting.torch];
    final next = order[(order.indexOf(state.flash) + 1) % order.length];
    state = state.copyWith(flash: next);
    await ref.read(cameraRepositoryProvider).setFlash(next);
  }

  Future<void> setZoom(double zoom) => ref.read(cameraRepositoryProvider).setZoom(zoom);

  FrameAspect? _appliedAspect;

  /// Tells the camera which frame ratio to save photos/videos in.
  /// The native side starts at 3:4 on every (re)start.
  Future<void> applyAspect(FrameAspect aspect) async {
    if (state.recording || state.processing) return;
    if (_appliedAspect == null && aspect == FrameAspect.r3x4) return;
    if (_appliedAspect == aspect) return;
    _appliedAspect = aspect;
    await ref.read(cameraRepositoryProvider).setAspect(aspect.width, aspect.height);
  }

  /// Switches the shutter between photo and video.
  Future<void> setMode(CaptureMode mode) async {
    if (mode == state.mode || state.recording || state.processing || state.capturing || state.phase != CameraPhase.ready) return;
    final previous = state.mode;
    state = state.copyWith(mode: mode);
    final r = await ref.read(cameraRepositoryProvider).setMode(mode);
    final f = r.failureOrNull;
    if (f != null) state = state.copyWith(mode: previous, failure: f);
  }

  /// Starts recording, or stops it and returns the saved clip.
  Future<Result<VideoReport>?> toggleRecording({required String noLocationText, String? locale}) async {
    if (state.processing || state.phase != CameraPhase.ready || state.mode != CaptureMode.video) return null;
    final uc = ref.read(recordVideoProvider);
    if (!state.recording) {
      final mic = await Permission.microphone.request();
      final started = await uc.start(audio: mic.isGranted);
      final f = started.failureOrNull;
      if (f != null) {
        state = state.copyWith(failure: f);
        return Err(f);
      }
      _recordStart = ref.read(ntpClockProvider).now();
      _locating = uc.locate();
      _noLocationText = noLocationText;
      _locale = locale;
      state = state.copyWith(recording: true, recordSeconds: 0, clearFailure: true);
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) => state = state.copyWith(recordSeconds: state.recordSeconds + 1));
      if (ref.read(settingsProvider).shutterSound) unawaited(SystemSound.play(SystemSoundType.click));
      return null;
    }
    return _finishRecording();
  }

  Future<Result<VideoReport>> _finishRecording() async {
    _recordTimer?.cancel();
    state = state.copyWith(recording: false, processing: true);
    try {
      final settings = ref.read(settingsProvider);
      final result = await ref.read(recordVideoProvider).finish(
            startedAt: _recordStart ?? ref.read(ntpClockProvider).now(),
            locating: _locating ?? Future.value(const LocationResult(LocationStatus.unavailable)),
            settings: settings,
            watermark: ref.read(watermarkProvider),
            noLocationText: _noLocationText,
            locale: _locale,
            heading: ref.read(headingStreamProvider).value,
            index: settings.photoCounter + 1,
          );
      return await result.when(
        ok: (record) async {
          await ref.read(settingsProvider.notifier).update((s) => s.copyWith(photoCounter: s.photoCounter + 1));
          final saved = await ref.read(saveToGalleryProvider).call(record.path);
          return Ok<VideoReport>(VideoReport(record: record, saved: saved.isOk));
        },
        err: (f) async {
          state = state.copyWith(failure: f);
          return Err<VideoReport>(f);
        },
      );
    } finally {
      state = state.copyWith(processing: false);
    }
  }

  Future<void> selectLens(String id) async {
    final r = await ref.read(cameraRepositoryProvider).setLens(id);
    final f = r.failureOrNull;
    if (f != null) state = state.copyWith(failure: f);
  }

  /// Switches between the back and front camera.
  Future<void> flipCamera() async {
    final active = state.status.activeLensId;
    final current = state.lenses.where((l) => l.id == active).firstOrNull;
    final wantFront = current?.type != LensType.front;
    final target = state.lenses.where((l) => wantFront ? l.type == LensType.front : l.type == LensType.main).firstOrNull;
    if (target != null) await selectLens(target.id);
  }

  /// [normalized] is in full-sensor-frame space (sent to the camera); [display]
  /// is where the reticle is drawn when the frame is cropped (defaults to [normalized]).
  Future<void> focusAt(Offset normalized, {Offset? display}) async {
    _focusTimer?.cancel();
    final wasLocked = state.focusLocked;
    state = state.copyWith(focusPoint: display ?? normalized, focusLocked: false);
    _focusTimer = Timer(const Duration(seconds: 2), () => state = state.copyWith(clearFocus: true));
    final repo = ref.read(cameraRepositoryProvider);
    if (wasLocked) await repo.lockFocus(false); // a new tap releases the old lock
    await repo.focusAt(normalized.dx, normalized.dy);
  }

  Future<void> toggleFocusLock() async {
    final next = !state.focusLocked;
    state = state.copyWith(focusLocked: next);
    await ref.read(cameraRepositoryProvider).lockFocus(next);
  }

  Future<void> setEv(double ev) async {
    state = state.copyWith(ev: ev);
    await ref.read(cameraRepositoryProvider).setExposure(ev);
  }

  void clearFailure() => state = state.copyWith(clearFailure: true);

  bool _countdownCancelled = false;

  /// Shoots, honouring the self-timer. Returns null when ignored or cancelled.
  Future<Result<CaptureReport>?> capture({required String noLocationText, String? locale}) async {
    if (state.capturing || state.countdown != null || state.phase != CameraPhase.ready) return null;
    final seconds = ref.read(settingsProvider).timerSeconds;
    if (seconds > 0 && !await _countdown(seconds)) return null;
    return _captureNow(noLocationText: noLocationText, locale: locale);
  }

  Future<bool> _countdown(int seconds) async {
    _countdownCancelled = false;
    for (var left = seconds; left > 0; left--) {
      state = state.copyWith(countdown: left);
      await Future<void>.delayed(const Duration(seconds: 1));
      if (_countdownCancelled) {
        state = state.copyWith(clearCountdown: true);
        return false;
      }
    }
    state = state.copyWith(clearCountdown: true);
    return true;
  }

  void cancelCountdown() => _countdownCancelled = true;

  /// Starts or stops repeated shooting every `intervalSeconds`.
  Future<void> toggleInterval({required String noLocationText, String? locale}) async {
    if (state.intervalActive) {
      state = state.copyWith(intervalActive: false);
      return;
    }
    final seconds = ref.read(settingsProvider).intervalSeconds;
    if (seconds <= 0 || state.phase != CameraPhase.ready) return;
    state = state.copyWith(intervalActive: true, intervalShots: 0);
    while (state.intervalActive && state.phase == CameraPhase.ready) {
      final r = await _captureNow(noLocationText: noLocationText, locale: locale);
      if (r != null && r.isOk) state = state.copyWith(intervalShots: state.intervalShots + 1);
      // Wait in short ticks so a stop request reacts quickly.
      for (var t = 0; t < seconds * 4 && state.intervalActive; t++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
  }

  Future<Result<CaptureReport>?> _captureNow({required String noLocationText, String? locale}) async {
    if (state.capturing) return null;
    state = state.copyWith(capturing: true, clearFailure: true);
    try {
      final settings = ref.read(settingsProvider);
      if (settings.shutterSound) unawaited(SystemSound.play(SystemSoundType.click));
      final heading = ref.read(headingStreamProvider).value;
      final result = await ref.read(capturePhotoProvider).call(
            settings: settings,
            watermark: ref.read(watermarkProvider),
            noLocationText: noLocationText,
            locale: locale,
            heading: heading,
            index: settings.photoCounter + 1,
          );
      return await result.when(
        ok: (outcome) async {
          await ref.read(settingsProvider.notifier).update((s) => s.copyWith(photoCounter: s.photoCounter + 1));
          final saved = await ref.read(saveToGalleryProvider).call(outcome.record.path);
          return Ok<CaptureReport>(CaptureReport(outcome: outcome, saved: saved.isOk));
        },
        err: (f) async {
          state = state.copyWith(failure: f);
          return Err<CaptureReport>(f);
        },
      );
    } finally {
      state = state.copyWith(capturing: false);
    }
  }
}

final cameraViewModelProvider = NotifierProvider<CameraViewModel, CameraUiState>(CameraViewModel.new);
