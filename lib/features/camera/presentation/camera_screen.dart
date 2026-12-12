import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../core/constants/quality_thresholds.dart';
import '../../../l10n/app_localizations.dart';
import '../../location/domain/entities/location_info.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../watermark/domain/usecases/build_watermark_lines.dart';
import '../../watermark/presentation/watermark_overlay.dart';
import '../domain/entities/camera_entities.dart';
import 'camera_view_model.dart';
import 'failure_text.dart';
import 'widgets/camera_controls.dart';
import 'widgets/camera_preview.dart';
import 'widgets/quick_options_sheet.dart';

final _clockProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => ref.read(ntpClockProvider).now()),
);

/// Height reserved below the preview for the zoom / mode / shutter panel.
const _bottomPanel = 236.0;

/// Video recording: Android (CameraX + Media3) and iOS (AVFoundation); see docs/DECISIONS.md.
final bool _videoSupported = Platform.isAndroid || Platform.isIOS;

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> with WidgetsBindingObserver {
  double _baseZoom = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(cameraViewModelProvider.notifier).start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final vm = ref.read(cameraViewModelProvider.notifier);
    if (state == AppLifecycleState.resumed) vm.start();
    if (state == AppLifecycleState.paused) vm.stop();
  }

  Future<void> _openAndRestart(String path) async {
    await context.push(path);
    if (mounted) await ref.read(cameraViewModelProvider.notifier).start();
  }

  Future<void> _shoot() async {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final vm = ref.read(cameraViewModelProvider.notifier);
    final settings = ref.read(settingsProvider);

    if (ref.read(cameraViewModelProvider).mode == CaptureMode.video) {
      final r = await vm.toggleRecording(noLocationText: l.noLocation, locale: locale);
      if (!mounted || r == null) return;
      r.when(
        ok: (report) => context.push(AppRoutes.view, extra: ViewArgs(record: report.record, justCaptured: true, saved: report.saved)),
        err: (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failureText(l, f)))),
      );
      return;
    }
    if (ref.read(cameraViewModelProvider).countdown != null) {
      vm.cancelCountdown();
      return;
    }
    if (settings.intervalSeconds > 0) {
      await vm.toggleInterval(noLocationText: l.noLocation, locale: locale);
      return;
    }
    final r = await vm.capture(noLocationText: l.noLocation, locale: locale);
    if (!mounted || r == null) return;
    r.when(
      ok: (report) {
        final o = report.outcome;
        if (ref.read(settingsProvider).scanAfterCapture) {
          context.push(AppRoutes.scan, extra: ScanArgs(o.record, continuous: true));
        } else {
          context.push(AppRoutes.view, extra: ViewArgs(record: o.record, blurry: o.blurry, lowLight: o.lowLight, justCaptured: true, saved: report.saved));
        }
      },
      err: (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failureText(l, f)))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final ui = ref.watch(cameraViewModelProvider);
    ref.watch(minimapPrefetcherProvider);
    final vm = ref.read(cameraViewModelProvider.notifier);
    ref.listen(settingsProvider.select((s) => s.aspect), (_, a) => vm.applyAspect(a));

    return Scaffold(
      backgroundColor: Colors.black,
      body: switch (ui.phase) {
        CameraPhase.permissionDenied => SafeArea(
            child: _Message(text: l.cameraPermissionNeeded, action: l.openSettings, onAction: openAppSettings, secondary: l.retry, onSecondary: vm.start),
          ),
        CameraPhase.error => SafeArea(child: _Message(text: failureText(l, ui.failure), action: l.retry, onAction: vm.start)),
        CameraPhase.initializing => const Center(child: CircularProgressIndicator()),
        CameraPhase.ready => _buildReady(context, l, ui, vm),
      },
    );
  }

  Widget _buildReady(BuildContext context, AppLocalizations l, CameraUiState ui, CameraViewModel vm) {
    final settings = ref.watch(settingsProvider);
    final latest = ref.watch(photosProvider).value?.firstOrNull;
    final loc = ref.watch(locationStreamProvider).value;
    final fullAspect = CameraPreviewTexture.aspectOf(ui.status);
    // Full frame for 3:4, otherwise the center crop that will be saved.
    // iOS records video 9:16 (1080p preset), so there even 3:4 is a crop.
    final fullIsPortraitVideo = Platform.isIOS && ui.mode == CaptureMode.video;
    // Android reports the region it really saves (wide ratios flip to tall when
    // the phone is held sideways); other platforms use the chosen ratio.
    final reported = ui.status.frameAspect;
    final double? cropAspect = reported > 0
        ? ((reported - fullAspect).abs() < 0.01 ? null : reported)
        : (settings.aspect == FrameAspect.r3x4 && !fullIsPortraitVideo ? null : settings.aspect.ratio);
    final aspect = cropAspect ?? fullAspect;
    final padding = MediaQuery.paddingOf(context);

    return Stack(
      children: [
        // Preview: exact 4:3 frame, same framing as the saved photo.
        Positioned.fill(
          top: padding.top + 64,
          bottom: _bottomPanel + padding.bottom,
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => _baseZoom = ui.status.zoom,
              onScaleUpdate: (d) {
                if (d.pointerCount >= 2) vm.setZoom(_baseZoom * d.scale);
              },
              onTapUp: (d) {
                final box = context.findRenderObject() as RenderBox;
                // Convert the tap into preview-relative coordinates.
                final area = Size(box.size.width, box.size.height - (padding.top + 64) - (_bottomPanel + padding.bottom));
                final fit = _fittedSize(area, aspect);
                final dx = (area.width - fit.width) / 2;
                final dy = (area.height - fit.height) / 2;
                final x = (d.localPosition.dx - dx) / fit.width;
                final y = (d.localPosition.dy - (padding.top + 64) - dy) / fit.height;
                if (x >= 0 && x <= 1 && y >= 0 && y <= 1) {
                  // The camera meters in full-frame space; map the cropped view back.
                  var fx = x, fy = y;
                  if (aspect > fullAspect) {
                    fy = 0.5 + (y - 0.5) * fullAspect / aspect;
                  } else if (aspect < fullAspect) {
                    fx = 0.5 + (x - 0.5) * aspect / fullAspect;
                  }
                  vm.focusAt(Offset(fx, fy), display: Offset(x, y));
                  if (settings.touchToShoot) _shoot();
                }
              },
              child: Stack(alignment: Alignment.center, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CameraPreviewTexture(
                    status: ui.status,
                    cropAspect: cropAspect,
                    child: Stack(fit: StackFit.expand, children: [
                      if (settings.grid) const GridLines(),
                      if (settings.watermarkEnabled) _LiveWatermark(index: settings.photoCounter + 1),
                      if (ui.focusPoint != null)
                        Align(
                          alignment: Alignment(ui.focusPoint!.dx * 2 - 1, ui.focusPoint!.dy * 2 - 1),
                          child: FocusReticle(locked: ui.focusLocked),
                        ),
                    ]),
                  ),
                ),
                if (ui.status.maxEv > ui.status.minEv)
                  Positioned(
                    right: 0,
                    top: 24,
                    bottom: 24,
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: SizedBox(
                        width: 180,
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8)),
                          child: Slider(
                            min: ui.status.minEv,
                            max: ui.status.maxEv,
                            value: ui.ev.clamp(ui.status.minEv, ui.status.maxEv),
                            onChanged: vm.setEv,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (ui.countdown != null)
                  Text('${ui.countdown}', style: const TextStyle(color: Colors.white, fontSize: 120, fontWeight: FontWeight.w200, shadows: [Shadow(blurRadius: 12)])),
              ]),
            ),
          ),
        ),

        // Top bar
        Positioned(
          top: padding.top + 8,
          left: 12,
          right: 12,
          child: Row(children: [
            // Left group shrinks to fit on narrow screens instead of overflowing.
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
            GlassButton(icon: flashIcon(ui.flash), tooltip: l.flash, active: ui.flash != FlashSetting.off, onTap: vm.cycleFlash),
            const SizedBox(width: 8),
            GlassButton(
              icon: Icons.timer_outlined,
              tooltip: l.timer,
              active: settings.timerSeconds > 0 || settings.intervalSeconds > 0,
              label: settings.timerSeconds > 0 ? '${settings.timerSeconds}s' : (settings.intervalSeconds > 0 ? '⟳${settings.intervalSeconds}s' : null),
              onTap: () => showQuickOptions(context),
            ),
            const SizedBox(width: 8),
            GlassButton(
              icon: ui.focusLocked ? Icons.lock : Icons.lock_open,
              tooltip: l.lockFocus,
              active: ui.focusLocked,
              onTap: vm.toggleFocusLock,
            ),
            const SizedBox(width: 8),
            GlassButton(
              icon: Icons.aspect_ratio_rounded,
              tooltip: l.aspectRatio,
              active: settings.aspect != FrameAspect.r3x4,
              onTap: ui.recording || ui.processing ? null : () => showQuickOptions(context),
            ),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GlassButton(icon: Icons.tune_rounded, tooltip: l.quickOptions, onTap: () => showQuickOptions(context)),
            const SizedBox(width: 8),
            GlassButton(icon: Icons.settings_rounded, tooltip: l.settings, onTap: () => _openAndRestart(AppRoutes.settings)),
          ]),
        ),
        Positioned(
          top: padding.top + 60,
          left: 0,
          right: 0,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (ui.recording) ...[
              StatusPill(icon: Icons.fiber_manual_record, text: '${l.recordingLabel}  ${_clock(ui.recordSeconds)}', color: Colors.redAccent),
              const SizedBox(width: 8),
            ] else ...[
              const _SteadyPill(),
              const SizedBox(width: 8),
            ],
            _gpsPill(l, loc),
          ]),
        ),

        // Bottom panel
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.only(bottom: padding.bottom + 12, top: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xDD000000)]),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ZoomButtons(status: ui.status, onZoom: vm.setZoom),
              const SizedBox(height: 10),
              if (_videoSupported)
                Opacity(
                  opacity: ui.recording || ui.processing ? 0.4 : 1,
                  child: ModeSwitch(mode: ui.mode, onChanged: vm.setMode, photoLabel: l.modePhoto, videoLabel: l.modeVideo),
                ),
              const SizedBox(height: 12),
              if (ui.intervalActive)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StatusPill(icon: Icons.fiber_manual_record, text: l.intervalRunning(ui.intervalShots), color: Colors.redAccent),
                ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _GalleryThumb(latestPath: latest == null ? null : (latest.isVideo ? latest.thumbPath : latest.path), label: l.gallery, onTap: () => _openAndRestart(AppRoutes.gallery)),
                ShutterButton(
                  onTap: _shoot,
                  busy: (ui.capturing && !ui.intervalActive) || ui.processing,
                  recording: ui.intervalActive || ui.countdown != null || ui.recording,
                  videoMode: ui.mode == CaptureMode.video,
                  label: l.shutter,
                ),
                GlassButton(
                  icon: Icons.cameraswitch_rounded,
                  tooltip: l.flipCamera,
                  onTap: ui.lenses.any((x) => x.type == LensType.front) && !ui.recording && !ui.processing ? vm.flipCamera : null,
                ),
              ]),
            ]),
          ),
        ),
        if (ui.processing)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black54,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l.processingVideo, style: const TextStyle(color: Colors.white, fontSize: 15)),
                ]),
              ),
            ),
          ),
      ],
    );
  }

  static String _clock(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  Widget _gpsPill(AppLocalizations l, LocationResult? loc) {
    final info = loc?.info;
    if (loc == null) return StatusPill(icon: Icons.gps_not_fixed, text: l.gpsSearching, color: Colors.white70);
    if (info == null) return StatusPill(icon: Icons.location_off, text: l.noLocation, color: Colors.orangeAccent);
    final acc = info.accuracyMeters;
    return StatusPill(icon: Icons.gps_fixed, text: acc == null ? l.gpsOk : '±${acc.round()} m', color: Colors.lightBlueAccent);
  }

  static Size _fittedSize(Size box, double aspect) {
    var w = box.width;
    var h = w / aspect;
    if (h > box.height) {
      h = box.height;
      w = h * aspect;
    }
    return Size(w, h);
  }
}

/// Rebuilds only when the steady/unsteady boolean flips, not on every
/// sensor sample, so the preview screen is not repainted at sensor rate.
class _SteadyPill extends ConsumerWidget {
  const _SteadyPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final steady = ref.watch(motionStreamProvider.select((m) {
      final v = m.value;
      return v == null || v < QualityThresholds.steadyMotion;
    }));
    return StatusPill(
      icon: steady ? Icons.check_circle : Icons.vibration,
      text: steady ? l.steady : l.holdSteady,
      color: steady ? Colors.greenAccent : Colors.amber,
    );
  }
}

class _GalleryThumb extends StatelessWidget {
  const _GalleryThumb({required this.latestPath, required this.label, required this.onTap});
  final String? latestPath;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(border: Border.all(color: Colors.white70, width: 2), borderRadius: BorderRadius.circular(14), color: Colors.white12),
            clipBehavior: Clip.antiAlias,
            child: latestPath == null
                ? const Icon(Icons.photo_library_rounded, color: Colors.white)
                : Image.file(File(latestPath!), fit: BoxFit.cover, cacheWidth: 160, errorBuilder: (_, _, _) => const Icon(Icons.broken_image, color: Colors.white)),
          ),
        ),
      );
}

/// Live overlay driven by the same config and text builder as the final photo.
class _LiveWatermark extends ConsumerWidget {
  const _LiveWatermark({required this.index});
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final config = ref.watch(watermarkProvider);
    final now = ref.watch(_clockProvider).value ?? ref.read(ntpClockProvider).now();
    final loc = ref.watch(locationStreamProvider).value;
    // Whole degrees only: avoids rebuilding the overlay on every compass tick.
    final heading = ref.watch(headingStreamProvider.select((h) => h.value?.roundToDouble()));
    final address = ref.watch(_addressProvider(loc?.info));
    final lines = BuildWatermarkLines.build(
      config,
      WatermarkData(
        time: now,
        location: loc?.info,
        address: address.value,
        headingDegrees: heading,
        index: index,
        noLocationText: l.noLocation,
        locale: Localizations.localeOf(context).toLanguageTag(),
      ),
    );
    return WatermarkOverlay(config: config, lines: lines);
  }
}

final _addressProvider = FutureProvider.autoDispose.family<String?, LocationInfo?>((ref, loc) async {
  if (loc == null) return null;
  return ref.watch(addressRepositoryProvider).addressFor(loc.latitude, loc.longitude);
});

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.action, required this.onAction, this.secondary, this.onSecondary});
  final String text;
  final String action;
  final VoidCallback onAction;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white54, size: 72),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 24),
            FilledButton(onPressed: onAction, child: Text(action)),
            if (secondary != null) TextButton(onPressed: onSecondary, child: Text(secondary!)),
          ]),
        ),
      );
}

