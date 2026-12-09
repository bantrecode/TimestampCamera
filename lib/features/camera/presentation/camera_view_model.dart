import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/providers.dart';
import '../../../core/result/result.dart';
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
  });

  final CameraPhase phase;
  final List<LensOption> lenses;
  final CameraStatus status;
  final FlashSetting flash;
  final double ev;
  final bool capturing;
  final Offset? focusPoint;
  final bool focusLocked;
  final Failure? failure;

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
  }) =>
      CameraUiState(
        phase: phase ?? this.phase,
        lenses: lenses ?? this.lenses,
        status: status ?? this.status,
        flash: flash ?? this.flash,
        ev: ev ?? this.ev,
        capturing: capturing ?? this.capturing,
        focusPoint: clearFocus ? null : (focusPoint ?? this.focusPoint),
        focusLocked: focusLocked ?? this.focusLocked,
        failure: clearFailure ? null : (failure ?? this.failure),
      );
}

/// What the review screen needs after a capture.
class CaptureReport {
  const CaptureReport({required this.outcome, required this.saved});
  final CaptureOutcome outcome;
  final bool saved;
}

class CameraViewModel extends Notifier<CameraUiState> {
  StreamSubscription<CameraStatus>? _sub;
  Timer? _focusTimer;

  @override
  CameraUiState build() {
    ref.onDispose(() {
      _sub?.cancel();
      _focusTimer?.cancel();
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
    final lenses = await repo.lenses();
    state = state.copyWith(phase: CameraPhase.ready, lenses: lenses.valueOrNull ?? const []);
  }

  Future<void> stop() async {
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

  Future<void> focusAt(Offset normalized) async {
    _focusTimer?.cancel();
    state = state.copyWith(focusPoint: normalized, focusLocked: false);
    _focusTimer = Timer(const Duration(seconds: 2), () => state = state.copyWith(clearFocus: true));
    await ref.read(cameraRepositoryProvider).focusAt(normalized.dx, normalized.dy);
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

  /// Runs the whole pipeline. Returns null while another capture is running.
  Future<Result<CaptureReport>?> capture({required String noLocationText, String? locale}) async {
    if (state.capturing || state.phase != CameraPhase.ready) return null;
    state = state.copyWith(capturing: true, clearFailure: true);
    try {
      final settings = ref.read(settingsProvider);
      final heading = ref.read(headingStreamProvider).value;
      final result = await ref.read(capturePhotoProvider).call(
            settings: settings,
            watermark: ref.read(watermarkProvider),
            noLocationText: noLocationText,
            locale: locale,
            heading: heading,
          );
      return await result.when(
        ok: (outcome) async {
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
